/*
 * vpad: a virtual game pad (uinput) for testing the game's menus over SSH,
 * on a DEV image. It looks like an Xbox 360 pad (xpad layout, 045e:028e),
 * which SDL knows as a game controller, so presses take the same path as a
 * real pad's.
 *
 *   vpad daemon &          create the pad; read commands from /run/vpad
 *   vpad up down a ...     send commands to the daemon, one press each
 *
 * Commands: up down left right a b x y start back lb rb (a short press),
 * "hold:<cmd>:<ms>" (a long press), "wait:<ms>", "quit".
 *
 * GPL-2.0-or-later.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define FIFO "/run/vpad"

static int ufd = -1;

static void emit(int type, int code, int value)
{
	struct input_event ev;
	memset(&ev, 0, sizeof(ev));
	ev.type = type;
	ev.code = code;
	ev.value = value;
	if (write(ufd, &ev, sizeof(ev)) != sizeof(ev))
		perror("vpad: write");
}

static void syn(void) { emit(EV_SYN, SYN_REPORT, 0); }

static void sleep_ms(int ms)
{
	struct timespec ts = { ms / 1000, (ms % 1000) * 1000000L };
	nanosleep(&ts, NULL);
}

static void abs_setup(int code, int min, int max, int flat)
{
	struct uinput_abs_setup a;
	memset(&a, 0, sizeof(a));
	a.code = code;
	a.absinfo.minimum = min;
	a.absinfo.maximum = max;
	a.absinfo.flat = flat;
	if (ioctl(ufd, UI_ABS_SETUP, &a) < 0)
		perror("vpad: UI_ABS_SETUP");
}

static int create(void)
{
	static const int keys[] = { BTN_A, BTN_B, BTN_X, BTN_Y, BTN_TL, BTN_TR,
		BTN_SELECT, BTN_START, BTN_MODE, BTN_THUMBL, BTN_THUMBR };
	struct uinput_setup us;
	size_t i;

	ufd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (ufd < 0) {
		perror("vpad: /dev/uinput (modprobe uinput?)");
		return -1;
	}
	ioctl(ufd, UI_SET_EVBIT, EV_KEY);
	for (i = 0; i < sizeof(keys) / sizeof(keys[0]); i++)
		ioctl(ufd, UI_SET_KEYBIT, keys[i]);
	ioctl(ufd, UI_SET_EVBIT, EV_ABS);
	abs_setup(ABS_X, -32768, 32767, 128);
	abs_setup(ABS_Y, -32768, 32767, 128);
	abs_setup(ABS_Z, 0, 255, 0);
	abs_setup(ABS_RX, -32768, 32767, 128);
	abs_setup(ABS_RY, -32768, 32767, 128);
	abs_setup(ABS_RZ, 0, 255, 0);
	abs_setup(ABS_HAT0X, -1, 1, 0);
	abs_setup(ABS_HAT0Y, -1, 1, 0);
	for (i = ABS_X; i <= ABS_RZ; i++)
		ioctl(ufd, UI_SET_ABSBIT, (int)i);
	ioctl(ufd, UI_SET_ABSBIT, ABS_HAT0X);
	ioctl(ufd, UI_SET_ABSBIT, ABS_HAT0Y);

	memset(&us, 0, sizeof(us));
	us.id.bustype = BUS_USB;
	us.id.vendor = 0x045e;
	us.id.product = 0x028e;
	us.id.version = 0x0114;
	snprintf(us.name, UINPUT_MAX_NAME_SIZE, "Microsoft X-Box 360 pad");
	if (ioctl(ufd, UI_DEV_SETUP, &us) < 0 || ioctl(ufd, UI_DEV_CREATE) < 0) {
		perror("vpad: create");
		return -1;
	}
	return 0;
}

/* One press: down, hold ms, up. */
static int press(const char *name, int ms)
{
	static const struct { const char *name; int key; } btn[] = {
		{ "a", BTN_A }, { "b", BTN_B }, { "x", BTN_X }, { "y", BTN_Y },
		{ "lb", BTN_TL }, { "rb", BTN_TR }, { "back", BTN_SELECT },
		{ "start", BTN_START }, { "guide", BTN_MODE } };
	static const struct { const char *name; int axis, value; } hat[] = {
		{ "up", ABS_HAT0Y, -1 }, { "down", ABS_HAT0Y, 1 },
		{ "left", ABS_HAT0X, -1 }, { "right", ABS_HAT0X, 1 } };
	size_t i;

	for (i = 0; i < sizeof(btn) / sizeof(btn[0]); i++)
		if (!strcmp(name, btn[i].name)) {
			emit(EV_KEY, btn[i].key, 1); syn();
			sleep_ms(ms);
			emit(EV_KEY, btn[i].key, 0); syn();
			return 0;
		}
	for (i = 0; i < sizeof(hat) / sizeof(hat[0]); i++)
		if (!strcmp(name, hat[i].name)) {
			emit(EV_ABS, hat[i].axis, hat[i].value); syn();
			sleep_ms(ms);
			emit(EV_ABS, hat[i].axis, 0); syn();
			return 0;
		}
	fprintf(stderr, "vpad: unknown command '%s'\n", name);
	return -1;
}

static int command(char *cmd)
{
	char *p;
	if (!strcmp(cmd, "quit"))
		return 1;
	if (!strncmp(cmd, "wait:", 5)) {
		sleep_ms(atoi(cmd + 5));
		return 0;
	}
	if (!strncmp(cmd, "hold:", 5) && (p = strchr(cmd + 5, ':'))) {
		*p = '\0';
		press(cmd + 5, atoi(p + 1));
		return 0;
	}
	press(cmd, 100);
	sleep_ms(250); /* the game polls the pads once a frame, and repeats */
	return 0;
}

static int daemon_main(void)
{
	char line[256];

	signal(SIGPIPE, SIG_IGN);
	if (create() < 0)
		return 1;
	unlink(FIFO);
	if (mkfifo(FIFO, 0600) < 0) {
		perror("vpad: " FIFO);
		return 1;
	}
	fprintf(stderr, "vpad: ready, commands to " FIFO "\n");
	for (;;) {
		FILE *f = fopen(FIFO, "r"); /* blocks until a writer opens it */
		if (!f)
			break;
		while (fgets(line, sizeof(line), f)) {
			char *tok, *save = NULL;
			for (tok = strtok_r(line, " \t\r\n", &save); tok;
			     tok = strtok_r(NULL, " \t\r\n", &save))
				if (command(tok) > 0) {
					fclose(f);
					goto out;
				}
		}
		fclose(f);
	}
out:
	ioctl(ufd, UI_DEV_DESTROY);
	close(ufd);
	unlink(FIFO);
	return 0;
}

int main(int argc, char **argv)
{
	FILE *f;
	int i;

	if (argc < 2) {
		fprintf(stderr, "usage: vpad daemon | vpad <command>...\n");
		return 2;
	}
	if (!strcmp(argv[1], "daemon"))
		return daemon_main();

	f = fopen(FIFO, "w");
	if (!f) {
		perror("vpad: " FIFO " (is 'vpad daemon' running?)");
		return 1;
	}
	for (i = 1; i < argc; i++)
		fprintf(f, "%s\n", argv[i]);
	fclose(f);
	return 0;
}
