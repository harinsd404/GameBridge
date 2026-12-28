// Test build only. DXMT serializes each device's Metal encoding thread.
// The release build has no profiling, logging or branch between renderers.
#ifdef GB_MEASURE
#include <mach/mach_time.h>
static _Thread_local uint64_t gbTicks, gbLists, gbSkipped;
static _Thread_local bool gbOptimized;
#define GB_SKIP(n) (saved += (n))
static void gbPresent(void) {
  static _Thread_local uint64_t frame, start;
  const uint64_t now = mach_absolute_time();
  if (frame && frame % 240 == 0) {
    mach_timebase_info_data_t clock;
    mach_timebase_info(&clock);
    double scale = (double)clock.numer / clock.denom;
    FILE *out = fopen(GB_MEASURE, "a");
    if (out) {
      fprintf(out, "%lld %llu %d %.3f %llu %.3f %llu\n", (long long)time(NULL),
              frame, gbOptimized, (now-start)*scale/1e6, gbLists,
              gbTicks*scale/1e6, gbSkipped);
      fclose(out);
    }
    gbOptimized = !gbOptimized;
    gbLists = gbTicks = gbSkipped = 0;
    start = now;
  }
  if (!frame) start = now;
  ++frame;
}
#else
#define GB_SKIP(n) ((void)0)
#endif
