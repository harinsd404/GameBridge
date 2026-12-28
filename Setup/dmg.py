# Settings for dmgbuild 1.6.7. The installer runs straight from this volume.
import os
app = os.path.abspath('build/Full/GameBridge Installer.app')
files = [app]
icon = os.path.join(app, 'Contents/Resources/GameBridge.icns')
format = "UDZO"
compression_level = 5
background = os.path.abspath('build/Disk/Install.png')
window_rect = ((210, 170), (560, 344))
icon_locations = {"GameBridge Installer.app": (280, 176)}
# SetFile's extension flag would add FinderInfo to the signed app.
icon_size = 128
text_size = 14
show_icon_preview = True
include_list_view_settings = False
