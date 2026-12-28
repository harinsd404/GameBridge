"""Build a separate GameBridge DXMT renderer for Highball x64 r29.

The pinned DXMT source is read-only. The derived source, including this
encoder specialization, is distributed under LGPL-2.1-or-later.
"""
import sys
from pathlib import Path

src, dst = map(Path,sys.argv[1:])
text = src.read_text()
start = text.index("static NTSTATUS\n_MTLRenderCommandEncoder_encodeCommands(void *obj)")
end = text.index("\n}",start) + 2
plain = text[start:end]
fast = plain
def replace(old, new):
    global fast
    if fast.count(old) != 1:
        raise ValueError("Unexpected DXMT command layout: " + old)
    fast = fast.replace(old,new)

replace("  while (next) {", """  // State is valid only within this one render encoder and command list.
  const struct wmtcmd_render_setrasterizerstate *raster = NULL;
  obj_handle_t pipeline = 0, depth = 0;
  bool hasDepth = false;
  int stencil = -1;
  while (next) {""")
replace("""      [encoder useResource:(id<MTLResource>)body->resource
                     usage:(MTLResourceUsage)body->usage
                    stages:(MTLRenderStages)body->stages];""","""      // Preserve order, resource lifetime, hazard boundaries and all access masks.
      const struct wmtcmd_base *item = next->next.ptr;
      id<MTLResource> group[32];
      unsigned count = 1;
      while (count != 32 && item && item->type == WMTRenderCommandUseResource) {
        const struct wmtcmd_render_useresource *other = (const void *)item;
        if (body->usage != other->usage || body->stages != other->stages) break;
        group[count++] = (id<MTLResource>)other->resource;
        next = item;
        item = item->next.ptr;
      }
      if (count == 1) {
        [encoder useResource:(id<MTLResource>)body->resource
                       usage:(MTLResourceUsage)body->usage stages:(MTLRenderStages)body->stages];
      } else {
        group[0] = (id<MTLResource>)body->resource;
        [encoder useResources:group count:count usage:(MTLResourceUsage)body->usage
                       stages:(MTLRenderStages)body->stages];
        GB_SKIP(count - 1);
      }""")
for field,selector in (("fill_mode","setTriangleFillMode"),("cull_mode","setCullMode"),
                       ("depth_clip_mode","setDepthClipMode"),("winding","setFrontFacingWinding")):
    line = next(line for line in fast.splitlines() if f"[encoder {selector}:" in line)
    replace(line, f"      if (!raster || body->{field} != raster->{field})\n  {line}\n      else GB_SKIP(1);")
line = next(line for line in fast.splitlines() if "[encoder setDepthBias:" in line)
replace(line, """      if (!raster || body->depth_bias != raster->depth_bias ||
          body->scole_scale != raster->scole_scale || body->depth_bias_clamp != raster->depth_bias_clamp)
  """ + line + "\n      else GB_SKIP(1);")
replace("      else GB_SKIP(1);\n      break;\n    }\n    case WMTRenderCommandSetViewports:",
        "      else GB_SKIP(1);\n      raster = body;\n      break;\n    }\n    case WMTRenderCommandSetViewports:")
replace("      [encoder setRenderPipelineState:(id<MTLRenderPipelineState>)body->pso];",
        """      if (!pipeline || pipeline != body->pso) {
        pipeline = body->pso;
        [encoder setRenderPipelineState:(id<MTLRenderPipelineState>)pipeline];
      } else GB_SKIP(1);""")
for field in ("dsso","depth_stencil_state"):
    replace(f"      [encoder setDepthStencilState:(id<MTLDepthStencilState>)body->{field}];",
            """      if (!hasDepth || depth != body->%s) {
        hasDepth = true;
        depth = body->%s;
        [encoder setDepthStencilState:(id<MTLDepthStencilState>)depth];
      } else GB_SKIP(1);""" % (field, field))
assert fast.count("[encoder setStencilReferenceValue:body->stencil_ref];") == 3
fast = fast.replace("      [encoder setStencilReferenceValue:body->stencil_ref];",
                    """      if (stencil != body->stencil_ref) {
        stencil = body->stencil_ref;
        [encoder setStencilReferenceValue:body->stencil_ref];
      } else GB_SKIP(1);""")

fast = fast.replace("  const struct wmtcmd_render_setrasterizerstate *raster = NULL;", "  unsigned saved = 0;\n  const struct wmtcmd_render_setrasterizerstate *raster = NULL;")
fast = fast.replace("  return STATUS_SUCCESS;", "#ifdef GB_MEASURE\n  gbSkipped += saved;\n#endif\n  return STATUS_SUCCESS;")
profile = Path(__file__).with_name("Measure.h").read_text()
def rename(body,name):
    return body.replace("_MTLRenderCommandEncoder_encodeCommands(void *obj)",name+"(void *obj)")
text = text[:start] + profile + "\n#ifdef GB_MEASURE\n" + rename(plain,"gbOriginal") + """
""" + rename(fast,"gbFast") + """
static NTSTATUS _MTLRenderCommandEncoder_encodeCommands(void *obj) {
  bool optimized = gbOptimized;
  uint64_t start = mach_absolute_time();
  int result = optimized ? gbFast(obj) : gbOriginal(obj);
  gbTicks += mach_absolute_time() - start;
  gbLists++;
  return result;
}
#elif defined(GB_METER_ONLY)
""" + plain + "\n#else\n" + fast + "\n#endif\n" + text[end:]
hook = "static NTSTATUS\n_MTLCommandBuffer_presentDrawable(void *obj) {"
assert text.count(hook)==1
text = text.replace(hook,Path(__file__).with_name("Frames.h").read_text()+"\n"+hook)
for field in ("arg","arg0"):
    line = next(l for l in text.splitlines() if "presentDrawable:" in l and l.rstrip("]; ").endswith("params->"+field))
    text = text.replace(line, "  gbMeasureDrawable((id<MTLDrawable>)params->"+field+");\n"+line)
for name in ("_MTLCommandBuffer_presentDrawable","_MTLCommandBuffer_presentDrawableAfterMinimumDuration"):
    hook = name+"(void *obj) {"
    assert text.count(hook) == 1
    text = text.replace(hook,hook+"\n#ifdef GB_MEASURE\n  gbPresent();\n#endif")
dst.write_text("// GameBridge Metal command batching, derived from DXMT 5c50790. LGPL-2.1-or-later.\n" + text)
