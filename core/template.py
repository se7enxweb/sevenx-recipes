# template.py <tree>: the change of the template: no variables, no ImageMagick and no imagick needed
import re,sys
t=sys.argv[1]
def ed(f,a,b):
    s=open(t+'/'+f).read(); assert s.count(a)==1,(f,a,s.count(a)); open(t+'/'+f,'w').write(s.replace(a,b))
ed('composer.json','"EzSystems\\\\EzPlatformEncoreBundle\\\\Composer\\\\ScriptHandler::compileAssets"','"yarn build:prod"')
ed('app/config/default_parameters.yml',"liip_imagine_driver: 'imagick'","liip_imagine_driver: 'gd'")
ed('app/config/ezplatform.yml',"""        # Set to false to disable ImageMagick processing; images will not be processed/converted
        enabled: true
        # Path to ImageMagick installation (e.g., /usr/bin/convert on Linux)
        path: '%imagemagick_path%'
""","""        # The Exponential kernel uses this program for its image sizes. Without it, it uses the PHP extension gd.
        # To use it, install ImageMagick, set "enabled: true", and take the # off the line "path".
        # A path to a file that does not exist stops every command, also with "enabled: false".
        enabled: false
        # path: '%imagemagick_path%'
""")
