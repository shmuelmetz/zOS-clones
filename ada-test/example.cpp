// Written by Claude (Opus 5.5): speed test, C++ version
#include <cstdio>
#include <chrono>
#include <vector>
typedef unsigned char byte; typedef byte Card[80];
__attribute__((noipa)) int find(const Card*d,int n,const byte*s,int len,int lo,int hi){
  int h=0; for(int r=0;r<n;r++){ for(int c=lo;c<=hi-len+1;c++){ int k=0; for(;k<len;k++) if(d[r][c-1+k]!=s[k]) break; if(k==len){h++;break;} } } return h;}
__attribute__((noipa)) void translate(Card*d,int n,const byte*t){ for(int r=0;r<n;r++) for(int c=0;c<80;c++) d[r][c]=t[d[r][c]]; }
int main(){ const int N=100000; Card*d=new Card[N]; byte t[256]; byte s[5]={33,34,35,36,37}; long long seed=1;
 for(int r=0;r<N;r++)for(int c=0;c<80;c++){seed=(seed*1103515245LL+12345)%2147483648LL; d[r][c]=(seed/65536)%64+1;}
 for(int i=0;i<256;i++)t[i]=i^1; int h=0; for(int r=1;r<=N;r++)if(r%7==0)for(int k=0;k<5;k++)d[r-1][59+k]=s[k]; using C=std::chrono::steady_clock; auto a=C::now();
 for(int i=0;i<60;i++)d[i][79]=i+1,h+=find(d,N,s,5,1,72); std::printf("find %f %d\n",std::chrono::duration<double>(C::now()-a).count(),h); a=C::now();
 for(int i=0;i<60;i++)translate(d,N,t); std::printf("translate %f\n",std::chrono::duration<double>(C::now()-a).count());
 long long q=0; for(int r=0;r<N;r++)for(int c=0;c<80;c++)q+=d[r][c]; std::printf("sum %lld\n",q);}
