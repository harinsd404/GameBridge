export GBROOT="$HOME/Library/Application Support/GameBridge"
E="$GBROOT/Engine"
G="$E/Frameworks/GStreamer.framework/Versions/1.0"
export PATH="$E/v10/wswine.bundle/bin:$PATH"
export WINEPREFIX="$GBROOT/Windows" WINEMSYNC=1 LANG=ko_KR.UTF-8 LC_ALL=ko_KR.UTF-8
export DYLD_LIBRARY_PATH="$E/Frameworks:$G/lib:$E/v10/wswine.bundle/lib/wine/x86_64-unix"
export GST_PLUGIN_SYSTEM_PATH_1_0="$G/lib/gstreamer-1.0" GST_PLUGIN_SCANNER="$G/libexec/gstreamer-1.0/gst-plugin-scanner" GST_REGISTRY="$GBROOT/gst-cache.bin"
export WINEDLLPATH_DXMT="$E/SharedSupport/renderer/dxmt/wine" WINEDLLPATH_D9VK="$E/SharedSupport/renderer/d9vk/wine"
export VK_DRIVER_FILES="$E/Resources/vulkan/icd.d/MoltenVK_icd.json"
export WINEDLLOVERRIDES="winemenubuilder.exe=d"
export MVK_CONFIG_LOG_LEVEL=1 WINEDEBUG=-all
export STEAM="$WINEPREFIX/drive_c/Program Files (x86)/Steam"
