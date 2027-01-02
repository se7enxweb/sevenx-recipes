# menus.sh: sourced by editor.sh on 3.3 with the correction; the two menus with the default set, and with toolbars of the project's own
F=config/packages/exponential_platform_custom_tags.yaml; cp $F "$O/ct.yaml"; W=config/packages/zz_own_toolbars.yaml; SA=${A#/}
m(){ run "cache:clear" php bin/console cache:clear; NODE_PATH=$RUNNER_TEMP/pw/node_modules "$NODE24" "$H/menu.js" $B $A "$O/pic" "$1" > "$O/m" 2>&1; c=$?; cat "$O/m"; [ $c = 0 ] && ok "menus, $1" || no "menus, $1"; }
c(){ python3 -I "$H/order.py" "$O/pic/$1.json" "$O/pic/$2.json" $3 && ok "order, $2" || no "order, $2"; }
none(){ printf 'exponential_platform_custom_tags:\n    tag_set: none\n' > $F; }
own(){ cat > $W <<Y
ezpublish:
    system:
        $1:
            fieldtypes:
                ezrichtext:
                    toolbars:
                        ezadd: {buttons: {eztable: {priority: 220}, ezheading: {priority: 180}$2}}
                        text: {buttons: {ezlink: {priority: 190}, ezbold: {priority: 170}$3}}
Y
}
none; m own; cp "$O/ct.yaml" $F; m default; c own default none
own admin_group '' ''; none; m own-group; cp "$O/ct.yaml" $F; own admin_group ', callout: {priority: 200}, faq: {visible: false}' ', abbreviation: {priority: 200}'; m group; c own-group group group
own $SA '' ''; none; m own-siteaccess; cp "$O/ct.yaml" $F; m siteaccess; c own-siteaccess siteaccess siteaccess
printf '' > $W; run cache:clear php bin/console cache:clear
