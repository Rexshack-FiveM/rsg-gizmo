fx_version 'cerulean'
game 'gta5'
name 'rsg-gizmo'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-gizmo'
description 'RSG object gizmo for FiveM for GTA V Enhanced: other resources call it to let a player place, move and turn props in the world'
shared_scripts { '@rsg-core/shared/locale.lua', 'shared/config.lua', 'shared/maths.lua' }
client_scripts { 'client/draw.lua', 'client/main.lua' }
server_scripts { 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
