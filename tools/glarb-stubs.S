/*
 * glarb-stubs.S -- exported GL extension entry points for Speed Dreams.
 *
 * Speed Dreams' renderer (ssggraph grshader.cpp, grmain.cpp) calls ARB/NV
 * extension functions such as glBindProgramARB as ordinary symbols, the way
 * Linux's libGL.so (GLX) used to export them. libglvnd's libOpenGL.so.0, the
 * only desktop-GL library on this image (no X11, so no libGL/GLX), exports
 * core functions only. Each stub here jumps through a pointer that
 * glarb.c fills from eglGetProcAddress when the library loads.
 *
 * Tail jump through x16 (intra-procedure-call scratch): all argument
 * registers, integer and FP, reach the real function untouched, whatever
 * its signature.
 *
 * Add a function: one STUB line. post-build.sh fails the build if the game
 * still needs a gl* symbol that nothing on the image defines.
 */

	.macro STUB name
	.section .rodata.glarb_names, "a"
.Lname_\name:
	.asciz "\name"

	.section .bss.glarb_ptrs, "aw", %nobits
	.balign 8
.Lptr_\name:
	.skip 8

	.section glarb_tab, "aw"
	.balign 8
	.quad .Lname_\name
	.quad .Lptr_\name

	.text
	.balign 4
	.globl \name
	.type \name, %function
\name:
	adrp x16, .Lptr_\name
	ldr x16, [x16, :lo12:.Lptr_\name]
	br x16
	.size \name, . - \name
	.endm

/* GL_ARB_multitexture (also aliased to core at compile time) */
	STUB glClientActiveTextureARB
	STUB glMultiTexCoord2fARB
	STUB glMultiTexCoord2fvARB

/* GL_ARB_vertex_program / GL_ARB_fragment_program */
	STUB glBindProgramARB
	STUB glDeleteProgramsARB
	STUB glGenProgramsARB
	STUB glProgramStringARB
	STUB glDisableVertexAttribArrayARB
	STUB glVertexAttrib1dARB
	STUB glVertexAttrib1dvARB
	STUB glVertexAttrib1fARB
	STUB glVertexAttrib1fvARB
	STUB glVertexAttrib1sARB
	STUB glVertexAttrib1svARB
	STUB glVertexAttrib2dARB
	STUB glVertexAttrib2dvARB
	STUB glVertexAttrib2fARB
	STUB glVertexAttrib2fvARB
	STUB glVertexAttrib2sARB
	STUB glVertexAttrib2svARB
	STUB glVertexAttrib3dARB
	STUB glVertexAttrib3dvARB
	STUB glVertexAttrib3fARB
	STUB glVertexAttrib3fvARB
	STUB glVertexAttrib3sARB
	STUB glVertexAttrib3svARB
	STUB glVertexAttrib4NbvARB
	STUB glVertexAttrib4NivARB
	STUB glVertexAttrib4NsvARB
	STUB glVertexAttrib4NubARB
	STUB glVertexAttrib4NubvARB
	STUB glVertexAttrib4NuivARB
	STUB glVertexAttrib4NusvARB
	STUB glVertexAttrib4bvARB
	STUB glVertexAttrib4dARB
	STUB glVertexAttrib4dvARB
	STUB glVertexAttrib4fARB
	STUB glVertexAttrib4fvARB
	STUB glVertexAttrib4ivARB
	STUB glVertexAttrib4sARB
	STUB glVertexAttrib4svARB
	STUB glVertexAttrib4ubvARB
	STUB glVertexAttrib4uivARB
	STUB glVertexAttrib4usvARB

/* GL_ARB_shader_objects */
	STUB glCreateProgramObjectARB
	STUB glCreateShaderObjectARB
	STUB glShaderSourceARB
	STUB glCompileShaderARB
	STUB glAttachObjectARB
	STUB glLinkProgramARB
	STUB glUseProgramObjectARB
	STUB glDeleteObjectARB
	STUB glGetObjectParameterivARB
	STUB glGetInfoLogARB
	STUB glGetUniformLocationARB
	STUB glUniform1iARB
	STUB glUniform1fARB
	STUB glUniform2fARB
	STUB glUniform3fARB
	STUB glUniform4fARB
	STUB glUniform4fvARB
	STUB glUniformMatrix4fvARB

/* GL_NV_vertex_program / NV_fragment_program: Mesa has neither; the game
   only calls them after finding the extension, which V3D never reports. */
	STUB glBindProgramNV
	STUB glDeleteProgramsNV
	STUB glGenProgramsNV
	STUB glLoadProgramNV
	STUB glProgramParameter4fvNV

	.section .note.GNU-stack, "", %progbits
