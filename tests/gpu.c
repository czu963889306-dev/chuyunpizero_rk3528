#define _GNU_SOURCE
#include <EGL/egl.h>
#include <GLES2/gl2.h>
#include <stdio.h>
#include <unistd.h>
#include <fcntl.h>
#include <string.h>
#include <dlfcn.h>
#define CHECK(x) do { if(!(x)){fprintf(stderr,"%s failed EGL %x GL %x\n",#x,eglGetError(),glGetError());return 1;} } while(0)
int main(int argc,char**argv) {
    void *dev=0;
    if(argc>1) {
        int fd=open(argv[1],O_RDWR);
        CHECK(fd>=0);
        void *(*create)(int)=dlsym(RTLD_DEFAULT,"gbm_create_device");
        CHECK(create); dev=create(fd); CHECK(dev);
    }
    EGLDisplay d=eglGetDisplay((EGLNativeDisplayType)dev);
    CHECK(d!=EGL_NO_DISPLAY);
    CHECK(eglInitialize(d,0,0));
    EGLint attr[]={EGL_RENDERABLE_TYPE,EGL_OPENGL_ES2_BIT,EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_NONE};
    EGLConfig cfg; EGLint n;
    CHECK(eglChooseConfig(d,attr,&cfg,1,&n)&&n);
    EGLint ctx[]={EGL_CONTEXT_CLIENT_VERSION,2,EGL_NONE},pb[]={EGL_WIDTH,64,EGL_HEIGHT,64,EGL_NONE};
    EGLContext c=eglCreateContext(d,cfg,EGL_NO_CONTEXT,ctx); CHECK(c);
    EGLSurface s=eglCreatePbufferSurface(d,cfg,pb); CHECK(s);
    CHECK(eglMakeCurrent(d,s,s,c));
    const char *name=(const char*)glGetString(GL_RENDERER);
    printf("EGL %s, GLES %s, renderer %s\n",eglQueryString(d,EGL_VENDOR),glGetString(GL_VERSION),name);
    CHECK(name&&strstr(name,"Mali"));
    GLuint p=glCreateProgram();
    const char *sh[]={"attribute vec2 pos;void main(){gl_Position=vec4(pos,0.,1.);}","precision mediump float;void main(){gl_FragColor=vec4(0.,1.,0.,1.);}"};
    for(int i=0;i<2;i++){GLuint h=glCreateShader(i?GL_FRAGMENT_SHADER:GL_VERTEX_SHADER);glShaderSource(h,1,sh+i,0);glCompileShader(h);glAttachShader(p,h);}
    glBindAttribLocation(p,0,"pos"); glLinkProgram(p); glUseProgram(p);
    GLfloat tri[]={-1,-1,1,-1,0,1};
    glVertexAttribPointer(0,2,GL_FLOAT,GL_FALSE,0,tri);glEnableVertexAttribArray(0);
    glViewport(0,0,64,64);
    for(int i=0;i<8;i++){
        glClearColor(1,0,0,1);glClear(GL_COLOR_BUFFER_BIT);
        glDrawArrays(GL_TRIANGLES,0,3);glFinish();
        unsigned char m[4]={},e[4]={};
        glReadPixels(32,32,1,1,GL_RGBA,GL_UNSIGNED_BYTE,m);glReadPixels(1,61,1,1,GL_RGBA,GL_UNSIGNED_BYTE,e);
        CHECK(glGetError()==GL_NO_ERROR&&m[0]==0&&m[1]==255&&e[0]==255&&e[1]==0);
    }
    puts("GLES2 triangle 8 frames readback OK");
    eglMakeCurrent(d,0,0,0);eglDestroyContext(d,c);eglDestroySurface(d,s);eglTerminate(d);return 0;
}
