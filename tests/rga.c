#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include "im2d.h"
static uint32_t a[128*128] __attribute__((aligned(4096))), b[128*128] __attribute__((aligned(4096)));
int main(void) {
    for(int i=0;i<128*128;i++) a[i]=0xff000000 | ((i*1033u)&0xffffff);
    rga_buffer_t src=wrapbuffer_virtualaddr_t(a,128,128,128,128,RK_FORMAT_RGBA_8888);
    rga_buffer_t dst=wrapbuffer_virtualaddr_t(b,128,128,128,128,RK_FORMAT_RGBA_8888);
    for(int t=0;t<16;t++) {
        a[t]^=0xffff;
        int r=imcopy_t(src,dst,1);
        if(r!=IM_STATUS_SUCCESS || memcmp(a,b,sizeof(a))) {fprintf(stderr,"copy failed status %d\n",r);return 1;}
    }
    puts("RGA 16 x 128x128 RGBA exact copies OK");
    for(int i=0;i<128*128;i++) a[i]=0xff112233;
    dst=wrapbuffer_virtualaddr_t(b,64,64,64,64,RK_FORMAT_RGBA_8888);
    int r=imresize_t(src,dst,0,0,IM_INTERP_DEFAULT,1);
    if(r!=IM_STATUS_SUCCESS || memcmp(a,b,64*64*4)){fprintf(stderr,"resize failed status %d pixel %08x\n",r,b[0]);return 2;}
    puts("RGA 128x128 -> 64x64 readback OK");
    return 0;
}
