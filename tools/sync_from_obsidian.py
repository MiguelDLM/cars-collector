import json, re, zipfile
from datetime import datetime
from pathlib import Path

ROOT = Path('/home/miguel/Documents/software/disney_cars_diecast_collector')
OBSIDIAN_FILE = Path('/home/miguel/Nextcloud/Notas/Obsidian/Personal/Familia/Coches de Cars.md')

with open(ROOT / 'assets/data/catalog.json') as f:
    catalog = json.load(f)

lookups = catalog['lookups']
characters = lookups['character']
releases = catalog['releases']
rel_by_id = {r['i']: r for r in releases}

full_collection_definitions = [
    # --- Fila 1 (Superior) ---
    ("Slim Hood (#9)", ["dp_2019_slim_hood_gby19", "dp_2025__slim_hood_gby19"], "Fila 1 - #9 Coche de carreras azul claro"),
    ("Francesco Bernoulli (#1 Original)", ["mainline_francesco_bernoulli", "dp_2011_francesco_bernoulli_v2811"], "Fila 1 - #1 El Fórmula 1 de Cars 2 (Original)"),
    ("Rayo McQueen (#95 Rust-eze Original)", ["mcqueen_mainline_classic", "dp_2019_lightning_mcqueen_flh53"], "Fila 1 - #95 Rojo clásico de Rust-eze (Original)"),
    ("Tractor", ["tractor_classic_155", "dp_2006_tractor_h6419"], "Fila 1 - Habitante de los campos de Radiador Springs"),
    ("Richie Gunzit (#70 Gasprin)", ["miguelito_richie_gunzit_70", "dp_2019_richie_gunzit_fll85"], "Fila 1 - #70 Corredor de Gasprin"),
    ("RPM #64 (Winford Bradford Rutherford)", ["miguelito_winford_rpm_64", "dp_2019_winford_bradford_rutherford_gcc60"], "Fila 1 - RPM #64 (Winford Bradford Rutherford)"),
    ("Barney Cones", ["miguelito_barney_cones", "dp_2024__barney_cones_htx84"], "Fila 1 - Camioneta azul de transporte"),
    ("The King / Strip Weathers (#43 Dinoco)", ["dp_2022__strip_weathers_aka_the_king_flm02", "dp_2006_strip_weathers_aka_the_king_h6413"], "Fila 1 - The King / Strip Weathers (#43 Dinoco)"),
    ("Red", ["dp_2017_red_fjj00", "dp_2018_red_fjj00", "dp_2026_red_jkw74"], "Fila 1 - El camión de bomberos"),
    ("Mate (Mater Bandera)", ["mater_mainline_classic", "dp_2006_mater_h6414"], "Fila 1 - La grúa oxidada clásica"),

    # --- Fila 2 ---
    ("Jackson Storm (#20 Next-Gen)", ["jackson_storm_mainline_classic", "dp_2020__jackson_storm_dxv34"], "Fila 2 - #20 Rival de nueva generación de Cars 3"),
    ("Rayo McQueen (#95 Policía)", ["dp_2026_lightning_mcqueen_deputy_hazzard_hlh70", "dp_2023__lightning_mcqueen_deputy_hazzard_hky55"], "Fila 2 - #95 Versión policía"),
    ("Re-Volting #84 (Dave Alternator)", ["miguelito_revolting_84", "dp_2008_dave_alternators_m6131"], "Fila 2 - Re-Volting #84 (Dave Alternator)"),
    ("Spare Mint #93 (Ernie Gearson)", ["miguelito_spare_mint_93", "dp_2008_ernie_gearson_m6134"], "Fila 2 - Spare Mint #93 (Ernie Gearson)"),
    ("Mario Andretti (#11 Racing Legend)", ["miguelito_mario_andretti_11", "dp_2023__mario_andretti_flm08"], "Fila 2 - #11 Mario Andretti leyenda"),
    ("Leak Less #52 (Claude Scruggs)", ["leakless_mainline_155", "dp_2006_leak_less_h6419"], "Fila 2 - Leak Less #52 (Claude Scruggs)"),
    ("Billy Oilchanger (#68 N2O Cola)", ["miguelito_billy_oilchanger_68", "dp_2020__billy_oilchanger_gkb07"], "Fila 2 - #68 Billy Oilchanger N2O Cola"),
    ("Komodo (Tokio Cars 2)", ["miguelito_komodo_tokyo", "dp_2024__komodo_hvb02"], "Fila 2 - Komodo Tokio Cars 2"),
    ("Fillmore", ["fillmore_mainline_155", "dp_2006_fillmore_h6418"], "Fila 2 - Fillmore kombi hippie"),
    ("Chick Hicks (#86 Original)", ["chick_hicks_mainline_classic", "dp_2018_chick_hicks_flh60"], "Fila 2 - #86 Chick Hicks original"),

    # --- Fila 3 ---
    ("Raoul ÇaRoule (#6 WGP / GRC)", ["mainline_raoul_caroule", "dp_2024__raoul_çaroule_(grc)_hty12"], "Fila 3 - #6 Raoul ÇaRoule"),
    ("Nicky B.", ["miguelito_nicky_b", "dp_2020__nicky_b._gkb80"], "Fila 3 - Nicky B. sedán amarillo"),
    ("Mood Springs #33 (Chuck Armstrong)", ["miguelito_mood_springs_33", "dp_2019_chuck_armstrong_gby23"], "Fila 3 - Mood Springs #33"),
    ("Sheriff", ["sheriff_mainline_classic", "dp_2020__sheriff_flm15"], "Fila 3 - Sheriff Mercury de policía"),
    ("Holley Shiftwell", ["dp_2020__holley_shiftwell_gkb32", "dp_2011_holley_shiftwell_v2801"], "Fila 3 - Holley Shiftwell agente Cars 2"),
    ("Chick Hicks (#86 HTB Café / Headset)", ["dp_2018_chick_hicks_with_headset_dxv48", "dp_2017_chick_hicks_with_headset_dxv48"], "Fila 3 - #86 Chick Hicks con auriculares / café"),
    ("Ottis", ["miguelito_ottis", "dp_2014_ottis_bhl44"], "Fila 3 - Ottis coche que se avería"),
    ("Flo", ["mainline_flo_with_tray_155", "dp_2006_flo_h6421"], "Fila 3 - Flo dueña del café V8"),
    ("Doc Hudson (#51 Fabulous)", ["doc_hudson_mainline_fabulous", "dp_2020__doc_hudson_gbv70"], "Fila 3 - #51 Doc Hudson Hornet"),
    ("Manny Flywheel (#68 N2O Cola)", ["miguelito_manny_flywheel_68", "dp_2021__manny_flywheel_grr54"], "Fila 3 - #68 Manny Flywheel N2O Cola"),

    # --- Fila 4 ---
    ("Sally Carrera", ["sally_mainline_classic", "dp_2006_sally_h6407"], "Fila 4 - Sally Porsche 911"),
    ("Gearsten Marshall (#04)", ["dp_2023__gearsten_marshall_hky32", "dp_2024__gearsten_marshall_hky32"], "Fila 4 - Gearsten Marshall"),
    ("Manji (Tokio Cars 2)", ["dp_2024__manji_hty04"], "Fila 4 - Manji Tokio Cars 2"),
    ("Shu Todoroki (#7 WGP)", ["mainline_shu_todoroki", "dp_2024__shu_todoroki_(grc)_hty16"], "Fila 4 - #7 Shu Todoroki Japón"),
    ("Luigi", ["luigi_mainline_classic", "dp_2006_luigi_h6424"], "Fila 4 - Luigi Fiat 500"),
    ("Ramone (Morado oscuro)", ["dp_2021__hydraulic_ramone_(purple)_gxg66", "dp_2019_hydraulic_ramone_(purple)_gbv54"], "Fila 4 - Ramone morado hidráulico"),
    ("Chick Hicks (#86 AliExpress)", ["dp_2015_chick_hicks_cdp21", "dp_2016_chick_hicks_cdp21"], "Fila 4 - #86 Chick Hicks clásico AliExpress"),
    ("Darrell Cartrip (#17)", ["dp_2021__darrell_cartrip_gcc02", "dp_2025__darrell_cartrip_gcc02"], "Fila 4 - #17 Darrell Cartrip comentarista"),
    ("Aiken Axler (#28 Nitroade)", ["dp_2021__aiken_axler_gxg35", "dp_2019_aiken_axler_gcd11"], "Fila 4 - #28 Aiken Axler Nitroade"),
    ("Rayo McQueen (#95 Rojo brillante AliExpress)", ["dp_2026_golden_promo_lightning_mcqueen_jmj86", "dp_2019_lightning_mcqueen_flh53"], "Fila 4 - #95 Rayo McQueen brillante AliExpress"),

    # --- Fila 5 (Miniaturas y Pitties) ---
    ("Wheeldell Lee (TV Van)", ["dp_2024__wheeldell_lee_gbv62"], "Fila 5 - Wheeldell Lee camioneta TV"),
    ("Pitties de Chick Hicks (x2)", ["dp_2022__chick_hicks_pitty_(wide)_m", "dp_2016_max_schnells_pitty_dhj40"], "Fila 5 - Pitties de Chick Hicks montacargas verdes"),
    ("Guido", ["guido_mainline_classic", "dp_2006_guido_h6419"], "Fila 5 - Guido montacargas azul"),
    ("Jessica (Pitty)", ["dp_2014_jessica_giampetrol_bdw82", "dp_2022__jessica_giampetrol_hfb84"], "Fila 5 - Jessica montacargas"),
    ("Logan Gearsall (Verde fosforescente)", ["dp_2024__logan_gearsall_hty09", "dp_2025__logan_gearsall_hty09"], "Fila 5 - Logan Gearsall verde fosforescente"),
    ("Lizzie", ["lizzie_mainline_classic", "dp_2006_lizzie_h6411"], "Fila 5 - Lizzie Ford T"),
    ("Noriyuki (Mini)", ["mini_2022_20"], "Fila 5 - Noriyuki mini"),
    ("Christina Wheeland (Mini)", ["dp_2025__christina_wheeland_m", "dp_2015_christina_wheeland_cjm48"], "Fila 5 - Christina Wheeland mini"),
    ("Van Campbell (News Van)", ["dp_2024__van_campbell_hty03"], "Fila 5 - Van Campbell camioneta noticias"),

    # --- Fila 6 (Empaques y Extras) ---
    ("Carla Veloso (#8 Brasil)", ["dp_2011_carla_veloso_v2811", "dp_2024__carla_veloso_(grc)_hty05"], "Fila 6 - #8 Carla Veloso"),
    ("Yokoza (Tokio Cars 2)", ["dp_2024__yokoza_hty07", "dp_2013_yokoza_y0509"], "Fila 6 - Yokoza"),
    ("Kyandee (Cars 2)", ["dp_2025__kyandee_m", "dp_2025__kyandee_hvb03"], "Fila 6 - Kyandee"),
    ("Justin Partson", ["dp_2016_justin_partson_dhj59"], "Fila 6 - Justin Partson camioneta oxidada"),
    ("Donna Pitts", ["dp_2013_donna_pitts_y7178", "dp_2022__donna_pitts_hfb48"], "Fila 6 - Donna Pitts coche rosa"),
    ("Haul Inngas (#79 Retread)", ["dp_2016_haul_inngas_dkg17", "dp_2019_haul_inngas_gcc09"], "Fila 6 - #79 Haul Inngas Retread"),
    ("Cruz Ramirez (#51 Dinoco)", ["dp_2026_dinoco_cruz_ramirez_dxv71", "dp_2020__cruz_ramirez_dxv35"], "Cruz Ramirez Dinoco #51"),
    ("Smokey", ["dp_2017_smokey_dxv37", "dp_2020__smokey_dxv37"], "Smokey mentor Thomasville"),
    ("Frank", ["frank_deluxe_155", "dp_2015_frank_cdp52"], "Frank la cosechadora gigante"),
    ("Francesco Bernoulli (#1 AliExpress)", ["dp_2023__francesco_bernoulli_m", "mainline_francesco_bernoulli"], "Francesco Bernoulli #1 AliExpress"),
    ("Profesor Z (Otto Wolfgang Zündapp)", ["dp_2011_professor_z_v2806", "dp_2012_professor_z_v2806"], "Profesor Z (Otto Wolfgang Zündapp)"),
    ("Sargento (Sarge)", ["sarge_mainline_155", "dp_2006_sarge_h6417"], "Sargento jeep militar"),
    ("Jonathan Shiftko / Wrenchworths", ["dp_2014_jonathan_shiftko_bhn94"], "Jonathan Shiftko"),
    ("Rayo McQueen (#95 Monster Truck chico)", ["offroad_mcqueen_500"], "Rayo McQueen Monster chico RS 500"),
    ("Rayo McQueen (#95 Monster Truck grande)", ["dp_2019_lightning_mcqueen_flh53"], "Rayo McQueen Monster grande"),
    ("Mack grande (Hauler)", ["dp_2009_mack_hauler_n9709"], "Mack grande hauler"),
    ("Mack pequeño (Cabina 1:55)", ["dp_2020__cars_3_mack_fcx78", "dp_2021__cars_3_mack_gxg70"], "Mack pequeño cabina"),
    ("Eric Braker (#5 SynerG)", ["nextgen_eric_braker_155", "dp_2018_eric_braker_flh57"], "Eric Braker #5 SynerG"),
    ("Floyd Mulvihill (#70 Gasprin)", ["dp_2014_floyd_mulvihill_bhl51", "dp_2019_floyd_mulvihill_(cars_3)_mat"], "Floyd Mulvihill #70 Gasprin"),
    ("Reina (Queen Elizabeth II)", ["dp_2012_the_queen_w6710"], "Reina Queen Elizabeth II"),
    ("Rayo McQueen (#95 Escala grande)", ["dp_2018_lightning_mcqueen_flm26", "dp_2026_lightning_mcqueen_flm26"], "Rayo McQueen escala grande"),
    ("Ponchy Wipeout (#90 Bumper Save)", ["dp_2015_ponchy_wipeout_cdp23", "dp_2017_ponchy_wipeout_(cars_3)_dxv66"], "Ponchy Wipeout #90 Bumper Save"),
    ("J.D. McPillar (#4 Tow Cap)", ["nextgen_jd_mcpillar_155", "dp_2021__j.d._mcpillar_gcc54"], "J.D. McPillar #4 Tow Cap"),
    ("Kevin Racingtire (#35 Shifty Drug)", ["dp_2015_kevin_racingtire_cdp22", "dp_2019_kevin_racingtire_gbv78"], "Kevin Racingtire #35 Shifty Drug"),
    ("Dexter Hoover", ["dp_2008_dexter_hoover_m6125", "dp_2022__dexter_hoover_with_checkered_flag_hfb60"], "Dexter Hoover bandera a cuadros"),
    ("Kevin Shiftright (#121 Clutch Aid)", ["dp_2020__kevin_shiftright_gkb15", "dp_2024__kevin_shiftright_gkb15"], "Kevin Shiftright #121 Clutch Aid"),
    ("Ruby 'Easy' Oaks (#51 Easy Idle)", ["dp_2015_ruby_easy_oaks_cdp70", "dp_2021__ruby_easy_oaks_grr52"], "Ruby 'Easy' Oaks #51 Easy Idle"),
    ("Estornudos (Snot Rod)", ["snot_rod_mainline_classic", "dp_2006_snot_rod_h6412"], "Estornudos Snot Rod tuner"),
    ("Sally Carrera (Color Changers)", ["cc_sally_hdm99", "cc_sally_v1605"], "Sally Carrera Color Changers"),
    ("Sargento (Color Changers)", ["cc_sarge_hmh91", "cc_sarge_t2950"], "Sargento Color Changers"),
    ("Marilyn", ["dp_2010_marilyn_v1617", "dp_2018_marilyn_fll81"], "Marilyn"),
    ("Rotor Turbosky (Helicóptero mini)", ["dp_mini__rotor_turbosky_(race_&_rescue)_m", "mini_2026_02"], "Rotor Turbosky Helicóptero mini"),
    ("Rayo McQueen (#95 Mini)", ["dp_mini__lightning_mcqueen_m"], "Rayo McQueen #95 mini"),
    ("Todd Marcus (#123 No Stall)", ["dp_2014_todd_marcus_bhw14", "dp_2021__todd_marcus_grr55"], "Todd Marcus #123 No Stall"),
    ("Demonio Veloz (Speed Demon)", ["road_speed_demon", "dp_2022__speed_demon_hht97"], "Demonio Veloz Speed Demon Cars on the Road"),

    # --- Personajes Adicionales y Variantes ---
    ("Tex Dinoco", ["dp_2008_tex_dinoco_l4147", "dp_2007_tex_dinoco_l4147"], "Tex Dinoco magnate"),
    ("Nile Speedcone", ["dp_2023__nile_speedcone_hky54", "dp_2025__nile_speedcone_hky54"], "Nile Speedcone auto verde aerodinámico"),
    ("Mate (Azul)", ["mater_mainline_classic", "dp_2006_mater_h6414"], "Mate Azul"),
    ("Mate (Casco de acrobacias)", ["mater_mainline_classic", "dp_2006_mater_h6414"], "Mate con casco de acrobacias"),
    ("Boost (Delincuente)", ["dp_2020__boost_with_flames_m", "dp_2016_boost_with_flames_mat"], "Boost delincuente de la carretera"),
    ("Mato (Hermana de Mate)", ["dp_2023__mato_hky46", "mato_cots_155"], "Mato hermana de Mate"),
    ("Mateo (Esposo de Mato)", ["dp_2023__mateo_hky51", "mateo_cots_155"], "Mateo esposo de Mato"),
    ("Todd Marcus (#123 Variante)", ["dp_2021__todd_marcus_grr55", "dp_2014_todd_marcus_bhw14"], "Todd Marcus #123 variante"),
    ("Rayo McQueen (#95 Sucio Thunder Hollow)", ["dp_2013_muddy_lightning_mcqueen_", "mcqueen_mainline_classic"], "Rayo McQueen #95 sucio Thunder Hollow"),
    ("Mr. Drippy (Pipa)", ["dp_2020__mr._drippy_dwb23", "dp_2017_mr._drippy_dwb23"], "Mr. Drippy pipa de agua"),
    ("Chisaki (Tokio Cars 2)", ["dp_2021__chisaki_gbv51", "dp_2022__chisaki_gbv51"], "Chisaki Tokio Cars 2"),
    ("Mama Bernoulli (Mama Topolino)", ["dp_2021__mama_bernoulli_grr50", "dp_2012_mama_topolino_w6702"], "Mama Bernoulli / Topolino mamá de Francesco"),
    ("Finn McMissile (Policía Cars 2)", ["dp_2023__finn_mcmissile_dkg43", "dp_2020__palace_danger_finn_mcmissile_gkb31"], "Finn McMissile policía Cars 2"),
    ("Finn McMissile (Agente Secreto Cars 2)", ["dp_2020__palace_danger_finn_mcmissile_gkb31", "dp_2023__finn_mcmissile_dkg43"], "Finn McMissile agente secreto con armas"),
    ("Timothy Twostroke (Fan McQueen)", ["dp_2022__timothy_twostroke_hfb51", "dp_2014_timothy_twostroke_bhw15"], "Timothy Twostroke fan del Rayo"),
    ("DJ (Delincuente)", ["dp_2020__dj_gkb40", "cc_dj_t5641"], "DJ delincuente de la carretera"),
    ("Wingo (Delincuente)", ["dp_glow__wingo_(glow_racers)_jdh68", "dp_2020_wingo_mat"], "Wingo delincuente de la carretera"),

    # --- 🇩🇪 Comprados en Alemania ---
    ("Estornudos (Snot Rod con luces)", ["dp_2026_snot_rod_with_flames_jjw78", "snot_rod_mainline_classic"], "Snot Rod con luces / llamas Alemania"),
    ("DJ (Con luces)", ["dp_2020__dj_gkb40", "cc_dj_hrx47"], "DJ con luces Alemania"),
    ("Wingo (Con luces)", ["dp_glow__wingo_(glow_racers)_jdh68"], "Wingo con luces Alemania"),
    ("Memo Rojas (#22 México Cars 2)", ["dp_2026_memo_rojas_jr._jjw73", "dp_2012_memo_rojas_jr._w6777"], "Memo Rojas Jr. #22 México Cars 2"),
    ("Dash Boardman (Camarógrafo)", ["dp_2021__dash_boardman_gby15", "dp_2022__dash_boardman_gby15"], "Dash Boardman camarógrafo"),
    ("Derek Wheeliams (Reportero micrófono)", ["dp_2021__derek_wheeliams_grr84", "dp_2022__derek_wheeliams_grr84"], "Derek Wheeliams reportero"),
    ("Nigel Gearsley (#9 WGP)", ["dp_2011_nigel_gearsley_v2813", "dp_2020__nigel_gearsley_with_flames_gjy87"], "Nigel Gearsley #9 WGP Gran Bretaña"),
    ("Revney Grillante (Taxi Cars 2)", ["dp_2015_chauncy_fares_cjl84"], "Chauncy Fares / Revney Grillante Taxi Cars 2"),
    ("Bobby Swift (#19 Octane Gain Color Changers)", ["cc_bobby_swift_gpb02", "cc_bobby_swift_jkp75"], "Bobby Swift #19 Octane Gain Color Changers"),
    ("Morgan Martin (Ambulancia 017)", ["dp_2025__morgan_martins_m", "dp_2025_morgan_martins_mat"], "Morgan Martin ambulancia 017"),
    ("Morgan Martin (Ambulancia mini 017)", ["dp_mini__morgan_martins_(race_&_rescue)_m"], "Morgan Martin ambulancia mini 017"),
    ("Clutch Aid Racing Tractor (Azul)", ["dp_2021__clutch_aid_racing_tractor_grr83", "dp_2026_clutch_aid_racing_tractor_grr83"], "Clutch Aid racing tractor azul"),
    ("Red (Edición Disneyland)", ["dp_2026_red_jkw74", "dp_2017_red_fjj00"], "Red camión de bomberos Disneyland"),
    ("Rayo McQueen (#95 Disneyland)", ["dp_2026_golden_promo_lightning_mcqueen_jmj86", "mcqueen_mainline_classic"], "Rayo McQueen #95 Disneyland"),
    ("Rayo McQueen (#95 Cavernícola Cars on the Road)", ["cots_cave_mcqueen_155", "cc_cave_lightning_mcqueen_hmd67"], "Rayo McQueen #95 Cavernícola"),
    ("Ryan 'Inside' Laney (#21 Blinkr)", ["nextgen_ryan_laney_155", "dp_2021__ryan_inside_laney_gxg38"], "Ryan 'Inside' Laney #21 Blinkr Next-Gen"),
    ("Fabulous Rayo McQueen (#95 Azul Doc)", ["dp_2020__fabulous_lightning_mcqueen_fgd57", "dp_2021__fabulous_lightning_mcqueen_gxg46"], "Fabulous Rayo McQueen #95 azul tributo a Doc"),
    ("Bertha", ["dp_2022__bertha_butterswagon_hfb71"], "Bertha"),
    ("Mate (Luminoso Glow in the dark)", ["dp_glow__mater_m", "mater_mainline_classic"], "Mate Glow in the dark"),
    ("Rayo McQueen (#95 Glow in the dark)", ["dp_glow__lightning_mcqueen_(glow_racers)_hpg78", "dp_mini__glow_lightning_mcqueen_m"], "Rayo McQueen #95 Glow in the dark"),
    ("Chase Racelott (#6 Vitoline)", ["nextgen_chase_racelott_155", "dp_2020__chase_racelott_gkb21"], "Chase Racelott #6 Vitoline Next-Gen"),
    ("Gogo Logano (#22 NASCAR)", ["dp_nasca_gogo_logano_hbg51", "dp_nasca_gogo_logano_(metallic)_hxw36"], "Gogo Logano #22 NASCAR"),
    ("Cruz Ramirez (#51 Glow in the dark)", ["dp_glow__cruz_ramirez_(glow_racers)_hpg81", "glow_cruz_ramirez"], "Cruz Ramirez #51 Glow in the dark"),
    ("Rayo McQueen (#95 Color Changers)", ["cc_cars_3_lightning_mcqueen_gny95", "mcqueen_mainline_classic"], "Rayo McQueen #95 Color Changers"),
    ("Rayo McQueen (#95 LQM Color Changers)", ["cc_cars_3_lightning_mcqueen_gny95"], "Rayo McQueen #95 LQM Color Changers"),
    ("Bubba Wheelhouse (#23 Transberry Juice)", ["nextgen_bubba_wheelhouse_155", "dp_2020__bubba_wheelhouse_gkb23"], "Bubba Wheelhouse #23 Transberry Juice Next-Gen"),
    ("Ramone (Luminoso Glow in the dark)", ["dp_glow__ramone_m", "dp_2021__hydraulic_ramone_(purple)_gxg66"], "Ramone Glow in the dark"),
    ("Jackson Storm (#20 Glow in the dark)", ["glow_jackson_storm", "dp_glow__jackson_storm_(glow_racers)_hpg82"], "Jackson Storm #20 Glow in the dark"),
    ("Ryan Newhouse (#12 Tank Coat)", ["nextgen_ryan_laney_155", "dp_2021__ryan_inside_laney_gxg38"], "Ryan Newhouse / Laney Tank Coat"),
    ("Nick Shift (#93 Mini Spare Mint)", ["dp_mini__nick_shift_m", "miguelito_spare_mint_93"], "Nick Shift #93 Mini Spare Mint"),
    ("Fillmore (Luminoso Glow in the dark)", ["dp_glow__fillmore_(glow_racers)_hpg80", "fillmore_mainline_155"], "Fillmore Glow in the dark"),
    ("Ramone Low rider amarillo", ["dp_2022__yellow_hydraulic_ramone_gcb96", "dp_2019_yellow_hydraulic_ramone_gcb96"], "Ramone Low rider amarillo"),
    ("Jackson Storm (Color Changers)", ["cc_jackson_storm_gdk07", "cc_jackson_storm_gny99"], "Jackson Storm Color Changers"),
    ("Paul Conrev (#90 Color Changers)", ["cc_paul_conrev_gpb00", "nextgen_paul_conrev_155"], "Paul Conrev #90 Color Changers"),
    ("Wingo (Luminoso Glow in the dark)", ["dp_glow__wingo_(glow_racers)_jdh68"], "Wingo Glow in the dark"),
    ("Speedy Comet (#21 Blinkr)", ["dp_2020__speedy_comet_gkb74", "dp_2021__speedy_comet_gxg76"], "Speedy Comet #21"),
    ("Francesco Bernoulli (Color Changers)", ["cc_francesco_bernoulli_hmh93", "mainline_francesco_bernoulli"], "Francesco Bernoulli Color Changers"),
    ("Darla Vanderson (The King fan)", ["dp_2022__darla_vanderson_hfb44", "dp_2016_darla_vanderson_dhj49"], "Darla Vanderson"),
    ("Jonas Carvers (#123 No Stall Next-Gen)", ["dp_2020__jonas_carvers_gkb22", "dp_2023__jonas_carvers_hlh61"], "Jonas Carvers #123 No Stall Next-Gen"),
    ("Barry DePedal (#54 RPM Next-Gen)", ["nextgen_barry_depedal_155", "dp_2020__barry_depedal_gkb76"], "Barry DePedal #54 RPM Next-Gen"),
    ("Carstin 'Ace' Dillon #3 (NASCAR)", ["dp_nasca_carstin_ace_dillon_hbg48", "dp_nasca_carstin_ace_dillon_(metallic)_hxw34"], "Carstin 'Ace' Dillon #3 NASCAR"),
    ("H.J. Hollis (#68 Color Changers)", ["cc_h.j._hollis_gpb01", "cc_h.j._hollis_jkp74"], "H.J. Hollis #68 Color Changers"),
    ("Flash Nilsson (Sweden Cars 2)", ["dp_2026_flash_nilsson_jjw75", "dp_2012_flash_nilsson_w6774"], "Flash Nilsson Cars 2"),
    ("Rayo McQueen (NASCAR)", ["dp_nasca_lightning_mcqueen_gyd39", "mcqueen_mainline_classic"], "Rayo McQueen NASCAR series"),
    ("Kathy Copter", ["dp_2021__kathy_copter_grr86", "dp_2022__kathy_copter_grr86"], "Kathy Copter helicóptero noticias"),
    ("Mr. Drippy (Mini Pipa)", ["dp_2020__mr._drippy_dwb23", "dp_2017_mr._drippy_dwb23"], "Mr. Drippy pipa mini"),
    ("Ramone (Mini)", ["dp_mini__ramone_m"], "Ramone Mini Racers"),
    ("Brick Yardley (#24 Vitoline Mini)", ["dp_mini__brick_yardley_m", "dp_2021__brick_yardley_grr20"], "Brick Yardley #24 Mini"),
    ("Mate (Mini)", ["dp_mini__mater_m"], "Mate Mini Racers"),
    ("Sheriff (Mini)", ["dp_mini__sheriff_(race_&_rescue)_m", "sheriff_mainline_classic"], "Sheriff Mini Racers"),
    ("Luigi (Mini)", ["dp_mini__luigi_m"], "Luigi Mini Racers"),
    ("Mate Rescate (Mini)", ["dp_mini__mater_(race_&_rescue)_m"], "Mate Rescate Mini"),
    ("Mate Team LQM (Mini)", ["dp_mini__rust_eze_mater_m", "dp_mini__mater_m"], "Mate Team LQM Mini"),
    ("Kabuto (Samurái Tokio AliExpress)", ["dp_2021__kabuto_grr79", "dp_2022__kabuto_grr79"], "Kabuto Samurái Tokio"),
]

owned_entries = []
items_dict = {}
seen_ids = set()

for num, (name, pref_ids, note) in enumerate(full_collection_definitions, 1):
    chosen_id = None
    for pid in pref_ids:
        if pid in rel_by_id:
            chosen_id = pid
            break
    if not chosen_id:
        print(f"Warning: No valid ID for #{num} {name}: {pref_ids}")
        continue
    
    r = rel_by_id[chosen_id]
    line = lookups['collectionType'][r['t']] if r.get('t', -1) >= 0 else ''
    code = r.get('c', '')
    
    if chosen_id not in seen_ids:
        seen_ids.add(chosen_id)
        entry = {
            'id': chosen_id,
            'name': r['n'],
            'year': r['y'],
        }
        if code:
            entry['code'] = code
        if line:
            entry['line'] = line
        owned_entries.append(entry)
        
    items_dict[chosen_id] = {
        'note': note,
        'price': None,
        'boughtAt': '',
        'purchaseDate': None,
        'name': r['n']
    }

# Read previous replaced photos if available
prev_backup = ROOT / 'backup' / 'aportacion-catalogo-20260828-1135' / 'collection.json'
replaced_photos = {}
if prev_backup.exists():
    prev_json = json.loads(prev_backup.read_text())
    replaced_photos = prev_json.get('replacedPhotos', {})

payload = {
    'format': 'cars-collector-collection',
    'formatVersion': 1,
    'exportedAt': datetime.now().isoformat(),
    'appVersion': '1.0.0 (3)',
    'currency': '€',
    'collectorLevel': 'enthusiast',
    'counts': {
        'owned': len(owned_entries),
        'wishlist': 0,
        'custom': 0,
        'annotated': len(items_dict),
        'replacedPhotos': len(replaced_photos)
    },
    'owned': owned_entries,
    'wishlist': [],
    'items': items_dict,
    'customReleases': [],
    'replacedPhotos': replaced_photos
}

out_json_backup = ROOT / 'backup' / 'mi-coleccion-obsidian.json'
out_json_backup.write_text(json.dumps(payload, indent=2, ensure_ascii=False))

out_json_root = ROOT / 'mi-coleccion-obsidian.json'
out_json_root.write_text(json.dumps(payload, indent=2, ensure_ascii=False))

print(f"\nSUCCESS: Generated JSON backups with {len(owned_entries)} cars!")

# Create complete ZIP bundle with all photos
photos_dir = ROOT / 'backup' / 'aportacion-catalogo-20260828-1135' / 'photos'
zip_path = ROOT / 'backup' / 'mi-coleccion-obsidian.zip'

with zipfile.ZipFile(zip_path, 'w', compression=zipfile.ZIP_DEFLATED) as z:
    z.writestr('collection.json', json.dumps(payload, indent=2, ensure_ascii=False))
    z.writestr('custom_releases.json', '[]')
    
    manifest = {
        'format': 'cars-collector-contribution',
        'formatVersion': 1,
        'exportedAt': datetime.now().isoformat(),
        'appVersion': '1.0.0 (3)',
        'counts': {
            'catalogReleases': len(releases),
            'customReleases': 0,
            'photos': len(replaced_photos),
            'photosReplacingCatalog': 0
        }
    }
    z.writestr('manifest.json', json.dumps(manifest, indent=2, ensure_ascii=False))
    
    if photos_dir.exists():
        photo_manifest = []
        for pfile in sorted(photos_dir.glob('*.*')):
            z.write(pfile, arcname=f'photos/{pfile.name}')
            matching_rids = [rid for rid, fn in replaced_photos.items() if fn == pfile.name]
            for rid in matching_rids:
                photo_manifest.append({
                    'releaseId': rid,
                    'file': f'photos/{pfile.name}',
                    'isCustom': False
                })
        z.writestr('photo_overrides.json', json.dumps(photo_manifest, indent=2, ensure_ascii=False))

print(f"SUCCESS: Generated ZIP bundle at {zip_path} (size: {zip_path.stat().st_size / 1024 / 1024:.2f} MB)")
