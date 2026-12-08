/*
 * powerkeyd -- run "poweroff" when a KEY_POWER press arrives on any input
 * device that can send one (the Raspberry Pi 5's power button is a
 * gpio-keys device; a USB keyboard's power key works too).
 *
 * Devices are re-scanned every few seconds, so a keyboard plugged in later is
 * picked up. No dependencies beyond libc.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define MAX_DEVS 32
#define RESCAN_MS 3000

#define BITS_PER_LONG (sizeof(long) * 8)
#define NLONGS(x) (((x) + BITS_PER_LONG - 1) / BITS_PER_LONG)
#define TEST_BIT(b, a) (((a)[(b) / BITS_PER_LONG] >> ((b) % BITS_PER_LONG)) & 1)

struct dev {
	int fd;
	char name[64];
};

static struct dev devs[MAX_DEVS];
static int ndevs;

static int has_power_key(int fd)
{
	unsigned long keys[NLONGS(KEY_CNT)];

	memset(keys, 0, sizeof(keys));
	if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keys)), keys) < 0)
		return 0;
	return TEST_BIT(KEY_POWER, keys);
}

static int is_open(const char *name)
{
	for (int i = 0; i < ndevs; i++)
		if (!strcmp(devs[i].name, name))
			return 1;
	return 0;
}

static void scan(void)
{
	DIR *d = opendir("/dev/input");
	struct dirent *e;

	if (!d)
		return;
	while ((e = readdir(d)) && ndevs < MAX_DEVS) {
		char path[300];
		int fd;

		if (strncmp(e->d_name, "event", 5) || is_open(e->d_name))
			continue;
		snprintf(path, sizeof(path), "/dev/input/%s", e->d_name);
		fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
		if (fd < 0)
			continue;
		if (!has_power_key(fd)) {
			close(fd);
			continue;
		}
		devs[ndevs].fd = fd;
		snprintf(devs[ndevs].name, sizeof(devs[ndevs].name), "%s", e->d_name);
		ndevs++;
	}
	closedir(d);
}

static void drop(int i)
{
	close(devs[i].fd);
	devs[i] = devs[--ndevs];
}

int main(void)
{
	for (;;) {
		struct pollfd pfd[MAX_DEVS];
		int n;

		scan();
		for (int i = 0; i < ndevs; i++) {
			pfd[i].fd = devs[i].fd;
			pfd[i].events = POLLIN;
		}
		n = poll(pfd, ndevs, RESCAN_MS);
		if (n <= 0)
			continue;
		for (int i = ndevs - 1; i >= 0; i--) {
			struct input_event ev;

			if (pfd[i].revents & (POLLERR | POLLHUP | POLLNVAL)) {
				drop(i);
				continue;
			}
			errno = 0;
			while (read(devs[i].fd, &ev, sizeof(ev)) == sizeof(ev)) {
				/* value 1 = press; ignore autorepeat (2) and release (0) */
				if (ev.type == EV_KEY && ev.code == KEY_POWER && ev.value == 1) {
					execl("/sbin/poweroff", "poweroff", (char *)NULL);
					perror("powerkeyd: exec poweroff");
				}
			}
			if (errno == ENODEV)
				drop(i);
		}
	}
}
