#include <stdio.h>
#include <string.h>
#include "table.h"
static const pdef_t OLD_TABLE[] = {
 {1,2,0x9000,0x4000,"nvs"},{1,0,0xD000,0x2000,"otadata"},{1,1,0xF000,0x1000,"phy_init"},
 {0,0x10,0x10000,0x15E000,"ota_0"},{0,0x11,0x170000,0x15E000,"ota_1"},{1,0x82,0x2CE000,0x132000,"storage"}};
static const pdef_t NEW_TABLE[] = {
 {1,2,0x9000,0x4000,"nvs"},{1,0,0xD000,0x2000,"otadata"},{1,1,0xF000,0x1000,"phy_init"},
 {0,0x10,0x10000,0x1C0000,"ota_0"},{0,0x11,0x1D0000,0x1C0000,"ota_1"},{1,0x82,0x390000,0x70000,"storage"}};
static void rd(const char*f,unsigned char*b){FILE*p=fopen(f,"rb");fread(b,1,PT_LEN,p);fclose(p);}
int main(){ int fails=0;
 for(int m=0;m<2;m++){ char fo[20],fn[20]; sprintf(fo,"old_%d.bin",m); sprintf(fn,"new_%d.bin",m);
  unsigned char o[PT_LEN],n[PT_LEN],out[PT_LEN]; rd(fo,o); rd(fn,n); pinfo_t i;
  int ok=pt_parse(o,&i); printf("md5=%d parse=%d count=%d has_md5=%d md5_ok=%d\n",m,ok,i.count,i.has_md5,i.md5_ok);
  printf(" old matches OLD=%d NEW=%d\n",pt_matches(o,&i,OLD_TABLE,6),pt_matches(o,&i,NEW_TABLE,6));
  int b=pt_build_new(o,&i,NEW_TABLE,6,out); int same=memcmp(out,n,PT_LEN)==0;
  printf(" build=%d identical_to_gen=%d\n",b,same); fails+=!(ok&&b&&same);
  pinfo_t j; pt_parse(n,&j); printf(" new matches NEW=%d OLD=%d\n",pt_matches(n,&j,NEW_TABLE,6),pt_matches(n,&j,OLD_TABLE,6));
  o[4*32+5]^=1; pinfo_t k; printf(" corrupted old parse=%d\n",pt_parse(o,&k)&&pt_matches(o,&k,OLD_TABLE,6));
 }
 for(int m=0;m<2;m++){ char fn[20]; sprintf(fn,"new_%d.bin",m); unsigned char n[PT_LEN],out[PT_LEN]; rd(fn,n);
  int b=pt_build(NEW_TABLE,6,m,out); int same=memcmp(out,n,PT_LEN)==0; printf("from scratch md5=%d build=%d identical_to_gen=%d\n",m,b,same); fails+=!(b&&same);}
{ static const pdef_t T8[]={{1,2,0x9000,0x4000,"nvs"},{1,0,0xD000,0x2000,"otadata"},{1,1,0xF000,0x1000,"phy_init"},{0,0x00,0x10000,0x90000,"factory"},{0,0x10,0xA0000,0x1C0000,"ota_0"},{1,0x82,0x260000,0x5A0000,"storage"}};
   static const pdef_t T16[]={{1,2,0x9000,0x4000,"nvs"},{1,0,0xD000,0x2000,"otadata"},{1,1,0xF000,0x1000,"phy_init"},{0,0x00,0x10000,0x90000,"factory"},{0,0x10,0xA0000,0x1C0000,"ota_0"},{1,0x82,0x260000,0xDA0000,"storage"}};
   unsigned char n[PT_LEN],out[PT_LEN];
   rd("new8_1.bin",n); pt_build(T8,6,1,out); int a=memcmp(out,n,PT_LEN)==0; printf("8MB identical_to_gen=%d\n",a);
   rd("new16_1.bin",n); pt_build(T16,6,1,out); int b=memcmp(out,n,PT_LEN)==0; printf("16MB identical_to_gen=%d\n",b); fails+=!(a&&b);}
 printf(fails?"FAIL\n":"ALL OK\n"); return fails;}
