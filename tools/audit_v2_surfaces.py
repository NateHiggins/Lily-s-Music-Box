"""Evaluate composed V2 UV/PBR/mip discovery without hiding legacy debt.

Returns 1 for any unresolved surface requirement. It does not certify visual
appearance or ledger contracts. Use a current inventory from the Godot lane.
"""
import argparse,collections,json,copy,math
from pathlib import Path

TRIPLETS = [('albedo_texture','roughness_texture','normal_texture'),
            ('albedo_tex','rough_tex','normal_tex'),
            ('albedo_map','roughness_map','normal_map'),
            ('steel_albedo','steel_roughness','steel_normal')]
# The companion's membrane wears the waking cell's skin (tardi_cell_skin_20261128):
# the same microscopy stocks and pose data under the cell's film.
MICROSCOPY_SHADERS = {'res://shaders/tardigrade_'+part+'.gdshader'
                      for part in ('interior','membrane','vacuole','cell_skin')}
MICROSCOPY_CHANNELS = tuple('micro_'+stock+'_'+channel
                           for stock in ('membrane','organ','mineral')
                           for channel in ('albedo','roughness','normal'))


def far_city_effect(draw, surface, material, textures):
    if (draw.get('owner_script') != 'res://scripts/building/orison_v2_city_far_motion.gd'
            or draw.get('owner') != 'FarDistricts/FarMotion'
            or material.get('type') != 'StandardMaterial3D' or not material.get('unshaded')
            or surface.get('vertices') != 4 or surface.get('triangles') != 2
            or surface['missing_uv'] or surface['nonfinite_uv'] or surface['degenerate_uv_triangles']):
        return None

    maps = material.get('maps', {})
    path = draw['path']
    if (path == 'FarDistricts/FarMotion/BridgeLamps' and not maps
            and material.get('billboard') and material.get('additive') and material.get('transparency') == 1):
        return 'distant_bridge_lamp_points'
    if (path == 'FarDistricts/FarMotion/ElWindows' and not maps
            and material.get('billboard') is False and material.get('additive') is False
            and material.get('transparency') == 0):
        return 'distant_el_light_strips'
    if (path == 'FarDistricts/FarMotion/ChimneySmoke' and set(maps) == {'albedo_texture'}
            and material.get('transparency') == 1 and material.get('additive') is False
            and textures.get(maps['albedo_texture'], {}).get('type') == 'GradientTexture2D'):
        return 'distant_chimney_smoke'
    return None


def evaluate(data):
    if data.get('schema')!='orison.v2-surface-inventory.v1':raise ValueError('unknown inventory schema')
    if data.get('passage_state')!='RESIDENT':raise ValueError('passage was not resident; scope incomplete')
    if not data.get('draws') or not data.get('meshes') or not data.get('materials'):
        raise ValueError('empty composed geometry scope')
    # A next pass is another material on the same geometry, not invisible debt.
    data=copy.deepcopy(data)
    extra=[]
    for draw in data['draws']:
        for index,key in enumerate(draw['materials']):
            material=data['materials'].get(key,{})
            depth=0
            while material.get('next_pass'):
                depth+=1;material=material['next_pass']
                pass_key=draw['path']+f'/next_pass_{index}_{depth}'
                data['materials'][pass_key]=material
                data['meshes'][pass_key]={'source':data['meshes'][draw['mesh']]['source'],'surfaces':[data['meshes'][draw['mesh']]['surfaces'][index]]}
                extra.append(dict(draw,path=pass_key,mesh=pass_key,materials=[pass_key]))
    data['draws'].extend(extra)
    findings=[];effects=[]
    for row in data.get('unhandled_geometry',[]):
        findings.append({'id':row['path'],'owner':'','owner_script':'','mesh':'','material_name':'','visible':True,'reasons':['unhandled_geometry:'+row['type']]})
    for draw in data['draws']:
        if draw['instances']==0:continue
        mesh=data['meshes'][draw['mesh']]
        for index,surface in enumerate(mesh['surfaces']):
            identity=draw['path']+':'+str(index);reasons=[]
            material=data['materials'].get(draw['materials'][index],{})
            maps=material.get('maps',{})
            # Explicit external effects only. Unshaded, transparent or flat
            # materials do not automatically become exempt physical stock.
            shader=material.get('shader','')
            distant_effect = far_city_effect(draw, surface, material, data['textures'])
            if distant_effect:
                effects.append({'id': identity, 'class': distant_effect});continue
            if (shader=='res://scripts/device/writer_smoke.gdshader' and
                draw.get('owner_script')=='res://scripts/device/hot_type_writer.gd'):
                effects.append({'id':identity,'class':'hot_type_smoke'});continue
            microscopy=(shader in MICROSCOPY_SHADERS and
                        draw.get('owner_script')=='res://scripts/dream/critters/dream_critter_controller.gd')
            # Exact-index vertex pose data is not a sampled physical surface.
            # Preserve its inventory record, but never mip/filter joint positions.
            if microscopy and 'blender_pose_tex' in maps:
                effects.append({'id':identity,'class':'vertex_pose_data','texture':maps['blender_pose_tex']})
                maps={key:value for key,value in maps.items() if key!='blender_pose_tex'}
            if (draw.get('surface_role')=='weather_optics' and
                draw.get('owner_script')=='res://scripts/building/deterministic_lightning_manager.gd' and
                draw['path'].split('/')[-1]=='GroundDischarge' and material.get('unshaded')):
                effects.append({'id':identity,'class':'lightning_emission'});continue
            if (draw.get('surface_role')=='weather_optics' and
                draw.get('owner_script')=='res://scripts/building/v2_weather_fx.gd' and
                draw['path'].split('/')[-1] in ('DrivingRainSpatter','LiveSnow','LiveHail','DrivingRainMiddle','RoadwayMist') and
                (material.get('unshaded') or material.get('shader_unshaded'))):
                effects.append({'id':identity,'class':'weather_optics'});continue
            if (draw.get('surface_role')=='weather_optics' and
                draw.get('owner_script')=='res://scripts/player/player_controller.gd' and
                draw['path'].split('/')[-1] in ('GPUWeatherRain','GPUWeatherSleet','GPUWeatherSnow','GPUWeatherHail','GPUWeatherSplash') and
                shader=='res://shaders/queens_precipitation_draw.gdshader' and material.get('shader_unshaded')):
                effects.append({'id':identity,'class':'weather_optics'});continue
            # The bar of light under a lit room's closed door: vertex-coloured,
            # unshaded and additive, with no maps to sample.
            if (draw.get('surface_role')=='door_light_spill' and
                draw.get('owner_script')=='res://scripts/building/orison_v2_night_glows.gd' and
                draw['path'].split('/')[-1].startswith('DoorSpill_') and
                material.get('unshaded') and material.get('additive') and not maps):
                effects.append({'id':identity,'class':'door_light_spill'});continue
            if (draw.get('surface_role')=='electric_corona' and
                draw.get('owner_script')=='res://scripts/building/orison_v2_st_elmo.gd' and
                shader=='res://shaders/v2_st_elmo_corona.gdshader' and
                material.get('shader_unshaded')):
                effects.append({'id':identity,'class':'electric_corona'});continue
            if (draw.get('surface_role')=='weather_optics' and
                draw.get('owner_script')=='res://scripts/building/orison_v2_exterior_cell.gd' and
                draw['path'].startswith('StreetAndBodega/ExteriorInstances/STREET_ORISON_01/') and
                draw['path'].split('/')[-1]=='IcePillar' and
                shader=='res://shaders/street_ice_pillar.gdshader' and material.get('shader_unshaded')):
                effects.append({'id':identity,'class':'urban_ice_light_pillar'});continue
            if (draw.get('surface_role')=='storm_volume' and
                draw.get('owner_script')=='res://scripts/building/exterior_detail_pass.gd' and
                material.get('name')=='V2_storm_volume' and material.get('shader_unshaded')):
                effects.append({'id':identity,'class':'storm_volume'});continue
            # The waking organism's light-only parts (dream_moss_colony_renderer.gd): its lensing cell membrane
            # (Lily's ruling waking_cell_surface_rule_20261109: "only the membrane is an optical effect"), the
            # spectral wake it leaves on the floor and its vapour bank. Each is admitted by its exact node, owner
            # and shader; the cell's tissue (organelles, cytoskeleton, cilia) samples registered recipes and is
            # checked as a physical surface. The older moss presentation and its ether motes are retired
            # (ruling dream_tissue_look_20261115).
            moss_owner=draw.get('owner_script')=='res://scripts/dream/dream_moss_colony_renderer.gd'
            leaf=draw['path'].split('/')[-1]
            if moss_owner and leaf=='Membrane' and shader=='res://shaders/waking_colony_membrane.gdshader':
                effects.append({'id':identity,'class':'dream_cell_membrane'});continue
            if moss_owner and leaf=='WakingTrail' and shader=='res://shaders/waking_colony_trail.gdshader':
                effects.append({'id':identity,'class':'dream_spectral_wake'});continue
            if moss_owner and leaf=='WakingVapor' and shader=='res://shaders/waking_colony_vapor.gdshader':
                effects.append({'id':identity,'class':'dream_vapor_volume'});continue
            if (shader=='res://shaders/lamp_optical_dust.gdshader' and
                draw.get('owner_script')=='res://scripts/building/orison_v2_lamp_atmosphere.gd'):
                effects.append({'id':identity,'class':'light_scattering_dust'});continue
            if (shader=='res://shaders/lamp_optical_dust.gdshader' and
                draw.get('owner_script')=='res://scripts/dream/entity/maintenance_tentacle_gang.gd' and
                draw['path'].split('/')[-1]=='FiniteSeamDroplets'):
                effects.append({'id':identity,'class':'finite_seam_scattering'});continue
            halo=(draw.get('surface_role')=='optical_halo' and
                  draw.get('owner_script')=='res://scripts/props/light_fixture_prop.gd' and
                  all(material.get(flag) for flag in ('unshaded','additive','billboard')))
            # Native radiator visuals have a script of their own, closer to
            # the three existing vapor puffs than the mechanical actor. Admit
            # only that named translucent effect subtree, never the casting,
            # pipework, packing or other native physical stock.
            color=material.get('color',[])
            native_union_vapor=(
                draw.get('owner_script')=='res://scripts/props/radiator_native_assembly.gd' and
                bool(draw.get('owner')) and
                draw['path'].startswith(draw['owner']+'/LocalizedUnionVapor/') and
                material.get('type')=='StandardMaterial3D' and
                isinstance(color,list) and len(color)==4 and 0<=color[3]<1)
            steam=(draw.get('surface_role')=='steam_volume' and
                   (draw.get('owner_script') in ('res://scripts/props/radiator_prop.gd','res://scripts/building/orison_v2_household_radiator.gd') or native_union_vapor) and
                   draw.get('geometry_transparency',0)>0)
            flame=(draw.get('surface_role')=='gas_flame' and
                   draw.get('owner_script') in ('res://scripts/props/stove_prop.gd','res://scripts/building/orison_v2_stove.gd') and
                   material.get('unshaded') and material.get('emissive') and material.get('transparency',0)>0)
            optical_effect=halo or steam or flame
            if (draw.get('surface_role')=='reservation_debug' and
                draw.get('owner_script')=='res://scripts/building/orison_v2_blockout.gd'):
                effects.append({'id':identity,'class':'reservation_debug'});continue
            if shader=='res://shaders/orison_waking_sky.gdshader':
                effects.append({'id':identity,'class':'sky_projection'});continue
            if shader=='res://shaders/lamp_optical_glass_haze.gdshader':
                effects.append({'id':identity,'class':'secondary_scattering_layer'});continue
            # Shower cone body and rising steam: soft untextured puffs drawn by the bathroom
            # moisture owner under a water fixture. Only that shader on those two named
            # emitters; the drops, splashes and every fixture casting stay ordinary surfaces.
            if (shader=='res://shaders/v2_shower_mist.gdshader' and
                draw.get('owner_script') in ('res://scripts/props/tap_prop.gd','res://scripts/props/clawfoot_bath_prop.gd') and
                bool(draw.get('owner')) and
                (draw['path']==draw['owner']+'/RisingSteam' or draw['path']==draw['owner']+'/WaterStream/ShowerSprayCone/ShowerMist')):
                effects.append({'id':identity,'class':'bath_steam'});continue
            if shader=='res://shaders/projected_film.gdshader':
                effects.append({'id':identity,'class':'projected_light'});continue
            if (material.get('name')=='M_fx_shadow' and maps.get('albedo_texture')=='res://assets/building/textures/T_fx_fx_shadow.png' and material.get('unshaded')):
                effects.append({'id':identity,'class':'contact_shadow_decal'});continue
            if surface['missing_uv']:reasons.append('missing_uv')
            if surface['nonfinite_uv']:reasons.append('nonfinite_uv')
            if surface['degenerate_uv_triangles']:reasons.append('collapsed_uv_triangles')
            clear_glass=(shader=='res://shaders/lamp_glass_surface.gdshader' and
                         maps.get('rough_tex')=='res://assets/building/textures/T_glass_rough.png' and
                         maps.get('normal_tex')=='res://assets/building/textures/T_glass_normal.png')
            if halo: effects.append({'id':identity,'class':'optical_halo'})
            if steam: effects.append({'id':identity,'class':'steam_volume'})
            if flame: effects.append({'id':identity,'class':'gas_flame'})
            # The hose arm is a camera-local cel overlay. Keep its UV checks
            # above, and keep world meshes and textured material passes in scope.
            arm_owner = draw.get('owner', '').split('/')
            first_person_arm = (
                draw.get('owner_script') == 'res://scripts/player/first_person_hose_arm.gd'
                and len(arm_owner) == 3 and arm_owner[0] == 'Player'
                and (arm_owner[1] == 'Camera3D' or arm_owner[1].startswith('@Camera3D@'))
                and arm_owner[2] == 'FirstPersonHoseArm'
                and draw['path'].startswith(draw['owner'] + '/HoseArmModel/')
                and material.get('type') == 'ShaderMaterial' and material.get('shader_unshaded')
                and shader in ('res://shaders/hose_arm_cel.gdshader', 'res://shaders/hose_arm_outline.gdshader')
                and not maps)
            if first_person_arm: effects.append({'id':identity,'class':'first_person_hose_arm'})
            # The reflected player is the same flat cel drawing (Lily, 2026-11-25): only
            # her own model under the player's avatar owner, with the arm's two shaders.
            toon_player = (
                draw.get('owner_script') == 'res://scripts/player/toon_player_avatar.gd'
                and draw.get('owner', '') == 'Player/ReflectedPlayer'
                and draw['path'].startswith(draw['owner'] + '/ToonLilyModel/')
                and material.get('type') == 'ShaderMaterial' and material.get('shader_unshaded')
                and shader in ('res://shaders/hose_arm_cel.gdshader', 'res://shaders/hose_arm_outline.gdshader')
                and not maps)
            if toon_player: effects.append({'id':identity,'class':'toon_player_avatar'})
            first_person_arm = first_person_arm or toon_player
            complete_maps=(all(maps.get(channel) for channel in MICROSCOPY_CHANNELS) if microscopy
                           else any(all(maps.get(channel) for channel in triplet) for triplet in TRIPLETS))
            if not optical_effect and not clear_glass and not first_person_arm and not complete_maps:
                reasons.append('incomplete_pbr_maps')
            if not optical_effect and material.get('type')=='StandardMaterial3D':
                if 'triplanar' not in material: reasons.append('uv_application_unobserved')
                elif material['triplanar']: reasons.append('uvs_bypassed_by_triplanar')
                if 'normal_enabled' not in material: reasons.append('normal_map_state_unobserved')
                elif not material['normal_enabled']: reasons.append('normal_map_disabled')
                if material.get('filter') not in (2,3,4,5):reasons.append('non_mipmapped_filter')
            if not optical_effect:
                if (shader.startswith('res://shaders/orison_surface') or material.get('mesh_uv_selector') or
                    shader in ('res://shaders/orison_owner_component.gdshader',
                               'res://shaders/orison_service_floor.gdshader',
                               'res://shaders/wall_encroachment.gdshader')):
                    if material.get('uv_mode') is None: reasons.append('uv_application_unobserved')
                    elif material['uv_mode'] != 0: reasons.append('uvs_bypassed_by_triplanar')
                for flag in ('has_normal_tex','has_rough_tex','has_albedo_tex'):
                    if material.get(flag) is False:reasons.append('disabled_shader_map:'+flag)
            for texture in set(maps.values()):
                row=data['textures'][texture]
                if row.get('type')=='ViewportTexture':
                    effects.append({'id':identity,'class':'live_display_signal','texture':texture});continue
                if not row['mips']:reasons.append('missing_loaded_mips:'+texture)
                elif 'mip_levels' in row and row['mip_levels']<int(math.log2(max(row['width'],row['height']))):
                    reasons.append('incomplete_loaded_mip_chain:'+texture)
            if material.get('type')=='ShaderMaterial' and 'mip_filters' in material:
                for channel,texture in maps.items():
                    if data['textures'][texture].get('type')!='ViewportTexture' and not material['mip_filters'].get(channel):
                        reasons.append('non_mipmapped_shader_sampler:'+channel)
            if reasons:findings.append({'id':identity,'owner':draw.get('owner',''),'owner_script':draw.get('owner_script',''),'mesh':mesh['source'],'material_name':material.get('name',''),'visible':draw['visible'],'reasons':sorted(set(reasons))})
    counts=collections.Counter(reason.split(':')[0] for finding in findings for reason in finding['reasons'])
    return {'evidence_class':'INERT','result':'FAIL' if findings else 'PASS_TECHNICAL_ONLY','visual_acceptance':'requires reviewed renders','counts':dict(counts),'failing_surfaces':len(findings),'findings':findings,'separate_effects':effects}

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--inventory',required=True);parser.add_argument('--out');args=parser.parse_args()
    report=evaluate(json.loads(Path(args.inventory).read_text()))
    if args.out:Path(args.out).write_text(json.dumps(report,indent=2)+'\n',newline='\n')
    print('V2 SURFACES:',report['result'],report['failing_surfaces'],'unresolved surfaces;',report['counts'])
    return 1 if report['findings'] else 0

if __name__=='__main__':raise SystemExit(main())
