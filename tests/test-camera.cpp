#include "codec.hpp"
#include <fstream>
#include <iterator>
int main() {
 try{
    std::ifstream src("pattern.jpg",std::ios::binary);
    std::vector<unsigned char> buf(std::istreambuf_iterator<char>(src),{});
    std::ofstream out("pattern.h264",std::ios::binary);
    Codec codec(17,2000000);
    int count=0;
    for (int i=0;i<34;i++){
        bool result=codec.process(buf.data(),buf.size(),i*1000000LL/17,[&](uint8_t *p, size_t n, int64_t){if(!count)out.write(reinterpret_cast<const char*>(codec.headers.data()),codec.headers.size());out.write(reinterpret_cast<const char*>(p),n);++count;});
        if(!result)return 1;
    }
    printf("%d frames JPEG to H264 via leap_camera/codec.hpp\n",count);
    return !(out.good() && count==34);
 } catch (const std::exception& e){fprintf(stderr,"%s\n",e.what());return 2;}
}
