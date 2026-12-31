#pragma once
#include <rk_mpi.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <stdexcept>
#include <string>
#include <vector>
#include <utility>
static constexpr int W=1280,H=720;
inline void check(int code, const char *msg){
    if(code<0) throw std::runtime_error(std::string(msg)+" ("+std::to_string(code)+")");
}
struct Codec {
    const unsigned W,H;
    MppCtx dec=nullptr,enc=nullptr;
    MppApi *jd=nullptr,*avc=nullptr;
    MppBufferGroup group=nullptr;
    MppBuffer src=nullptr,raw=nullptr,bitstream=nullptr;
    MppFrame frame=nullptr;
    int fps, rate;
    std::vector<uint8_t> headers;
    Codec(int fps_,int rate_,int width=::W,int height=::H,bool jpeg=true):W(width),H(height),fps(fps_),rate(rate_){
        if(jpeg){
        check(mpp_create(&dec,&jd),"create decoder");
        check(mpp_init(dec,MPP_CTX_DEC,MPP_VIDEO_CodingMJPEG),"start JPEGD");
        MppFrameFormat fmt=MPP_FMT_YUV420SP;
        check(jd->control(dec,MPP_DEC_SET_OUTPUT_FORMAT,&fmt),"request NV12");
        RK_S64 timeout=1000;
        check(jd->control(dec,MPP_SET_OUTPUT_TIMEOUT,&timeout),"decoder timeout");
        }
        check(mpp_buffer_group_get_internal(&group,MPP_BUFFER_TYPE_DRM),"DMA buffers");
        if(jpeg)check(mpp_buffer_get(group,&src,2*W*H),"JPEG buffer");
        check(mpp_buffer_get(group,&raw,4*W*H),"YUV buffer");
        check(mpp_buffer_get(group,&bitstream,W*H),"AVC buffer");
        check(mpp_frame_init(&frame),"frame");
        mpp_frame_set_buffer(frame,raw);
    }
    void startEncoder(){
        int hs=mpp_frame_get_hor_stride(frame),vs=mpp_frame_get_ver_stride(frame);
        auto fmt=mpp_frame_get_fmt(frame);
        fprintf(stderr,"Input %ux%u stride %dx%d fmt %x -> RKVENC H264 %d bps, GOP %d\n",
          mpp_frame_get_width(frame),mpp_frame_get_height(frame),hs,vs,fmt,rate,fps);
        if(mpp_frame_get_width(frame)!=W || mpp_frame_get_height(frame)!=H ||
          (fmt!=MPP_FMT_YUV420SP && fmt!=MPP_FMT_YUV422SP && fmt!=MPP_FMT_BGR888))throw std::runtime_error("unexpected encoder input");
        check(mpp_create(&enc,&avc),"create encoder");
        check(mpp_init(enc,MPP_CTX_ENC,MPP_VIDEO_CodingAVC),"start RKVENC");
        RK_S64 timeout=1000;
        check(avc->control(enc,MPP_SET_OUTPUT_TIMEOUT,&timeout),"encoder timeout");
        MppEncCfg cfg=nullptr;
        check(mpp_enc_cfg_init(&cfg),"cfg");
        check(avc->control(enc,MPP_ENC_GET_CFG,cfg),"get cfg");
        auto set=[&](const char* k,int v){check(mpp_enc_cfg_set_s32(cfg,k,v),k);};
        set("prep:width",W); set("prep:height",H);
        set("prep:hor_stride",hs); set("prep:ver_stride",vs);
        set("prep:format",fmt);
        set("rc:mode",MPP_ENC_RC_MODE_VBR);
        set("rc:fps_in_flex",0); set("rc:fps_in_num",fps); set("rc:fps_in_denom",1);
        set("rc:fps_out_flex",0); set("rc:fps_out_num",fps); set("rc:fps_out_denom",1);
        set("rc:gop",fps);
        set("rc:bps_target",rate); set("rc:bps_max",rate*5/4); set("rc:bps_min",rate/8);
        set("rc:qp_init",-1); set("rc:qp_min",18); set("rc:qp_max",46);
        set("rc:qp_min_i",18); set("rc:qp_max_i",42);
        set("h264:profile",66); set("h264:level",31);
        set("h264:cabac_en",0); set("h264:trans8x8",0);
        check(avc->control(enc,MPP_ENC_SET_CFG,cfg),"configure RKVENC");
        mpp_enc_cfg_deinit(cfg);
        MppEncHeaderMode hdr=MPP_ENC_HEADER_MODE_EACH_IDR;
        check(avc->control(enc,MPP_ENC_SET_HEADER_MODE,&hdr),"SPS PPS mode");
        MppPacket p=nullptr;
        check(mpp_packet_init_with_buffer(&p,bitstream),"header");
        mpp_packet_set_length(p,0);
        check(avc->control(enc,MPP_ENC_GET_HDR_SYNC,p),"SPS PPS");
        auto ptr=static_cast<uint8_t*>(mpp_packet_get_pos(p));
        headers.assign(ptr,ptr+mpp_packet_get_length(p));
        mpp_packet_deinit(&p);
    }
    template<class Send> bool process(const void *jpeg,size_t len,int64_t us,Send send){
        if(len<100 || len>mpp_buffer_get_size(src))return false;
        MppPacket jp=nullptr;
        check(mpp_packet_init_with_buffer(&jp,src),"input packet");
        mpp_buffer_sync_begin(src);
        memcpy(mpp_buffer_get_ptr(src),jpeg,len);
        mpp_buffer_sync_end(src);
        mpp_packet_set_length(jp,len);
        mpp_packet_set_pts(jp,us);
        mpp_meta_set_frame(mpp_packet_get_meta(jp),KEY_OUTPUT_FRAME,frame);
        check(jd->decode_put_packet(dec,jp),"JPEG submit");
        MppFrame got=nullptr;
        check(jd->decode_get_frame(dec,&got),"JPEG output");
        mpp_packet_deinit(&jp);
        if(!got || got!=frame)throw std::runtime_error("JPEG buffer lost");
        if(mpp_frame_get_errinfo(frame)||mpp_frame_get_discard(frame))return false;
        return encode(us,send);
    }
    template<class Send> bool encode(int64_t us,Send send){
        if(!enc)startEncoder();
        MppFrame in=nullptr;
        check(mpp_frame_init(&in),"encoder frame");
        mpp_frame_set_width(in,W); mpp_frame_set_height(in,H);
        mpp_frame_set_hor_stride(in,mpp_frame_get_hor_stride(frame));
        mpp_frame_set_ver_stride(in,mpp_frame_get_ver_stride(frame));
        mpp_frame_set_fmt(in,mpp_frame_get_fmt(frame));
        mpp_frame_set_pts(in,us);
        mpp_frame_set_buffer(in,raw);
        MppPacket out=nullptr;
        check(mpp_packet_init_with_buffer(&out,bitstream),"encoder packet");
        mpp_packet_set_length(out,0);
        mpp_meta_set_packet(mpp_frame_get_meta(in),KEY_OUTPUT_PACKET,out);
        check(avc->encode_put_frame(enc,in),"H264 submit");
        mpp_frame_deinit(&in);
        check(avc->encode_get_packet(enc,&out),"H264 output");
        if(!out)throw std::runtime_error("no H264 packet");
        size_t bytes=mpp_packet_get_length(out);
        if(bytes)send(static_cast<uint8_t*>(mpp_packet_get_pos(out)),bytes,us);
        mpp_packet_deinit(&out);
        return bytes>0;
    }
    ~Codec(){
        if(enc)mpp_destroy(enc);
        if(dec)mpp_destroy(dec);
        if(frame)mpp_frame_deinit(&frame);
        if(src)mpp_buffer_put(src);
        if(raw)mpp_buffer_put(raw);
        if(bitstream)mpp_buffer_put(bitstream);
        if(group)mpp_buffer_group_put(group);
    }
};

