// Optional display telemetry. Measure presented drawables, not CPU submissions.
// The process keeps one rolling interval and replaces a single local sample.
#include <pthread.h>
#include <stdlib.h>
static pthread_mutex_t frameLock = PTHREAD_MUTEX_INITIALIZER;
static char meterPath[PATH_MAX];
static void configureMeter(void) {
  const char *id = getenv("GAMEBRIDGE_METER_ID"), *home = getenv("HOME");
  if (!id || !home || !*id || strlen(id)>10 || strspn(id,"0123456789")!=strlen(id)) return;
  if (snprintf(meterPath,sizeof meterPath,"%s/Library/Caches/local.gamebridge.launcher/Frames/%s.txt",home,id)>=(int)sizeof meterPath) meterPath[0]=0;
}
static int compareTimes(const void *a, const void *b) {
  double l=*(const double *)a, r=*(const double *)b;
  return (l>r)-(l<r);
}
static void gbDisplayTick(double time) {
  if (!(time>0)) return;
  static double last, start, deltas[512];
  static unsigned count;
  pthread_mutex_lock(&frameLock);
  if (time>last) {
    if (!last || time-last>3.0) { start=time; count=0; }
    else {
      deltas[count++]=(time-last)*1000.0;
      if (time-start>=1.0 || count==512) {
        qsort(deltas,count,sizeof(double),compareTimes);
        double mean=(time-start)*1000.0/count, p95=deltas[(count*95+99)/100-1];
        count=0; start=time;
        // Publish integer microseconds independent of the game's locale.
        char values[100]; int len=snprintf(values,sizeof values,"%d %lld %lld\n",getpid(),llround(mean*1000),llround(p95*1000));
        @autoreleasepool {
          NSData *sample=[NSData dataWithBytes:values length:len];
          [sample writeToFile:[NSString stringWithUTF8String:meterPath] atomically:YES];
        }
      }
    }
    last=time;
  }
  pthread_mutex_unlock(&frameLock);
}
static void gbMeasureDrawable(id<MTLDrawable> d) {
  static pthread_once_t once=PTHREAD_ONCE_INIT;
  pthread_once(&once, configureMeter);
  if (meterPath[0] && [d respondsToSelector:@selector(addPresentedHandler:)]) {
    [d addPresentedHandler:^(id<MTLDrawable> shown){ gbDisplayTick(shown.presentedTime); }];
  }
}
