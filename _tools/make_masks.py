"""Masks for the see-through dungeon map (Maps/MiniOverlay.lua).
Cave stencil: the shape of the cave on Blizzard's dungeon map (everything but the parchment), white with alpha,
saved SQUARE 512x512: the map in the middle, empty above and below (or left and right) - a square turns the same
whatever the angle, so the see-through map can be rotated (Maps/MiniOverlay.lua places it as a square of the map's
longer side, centred on the map).
Usage: python _tools/make_masks.py [map ...]   (needs the source pictures in _tools/publish)"""
import os
import numpy as np
from PIL import Image, ImageFilter, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Media", "Masks")

# per map: source picture, its size, the area the cave lies in (x0,y0,x1,y1), areas to leave out (title, drawings)
# box = (x, y, w, h): take the picture from that rectangle of src (a Leatrix sheet) and scale it to w x h.
# The game's (classic) picture can differ from today's Blizzard file (Wailing Caverns lost its east half later),
# so where it does, the shape comes from the Leatrix sheet - the same classic drawing, 1024x683 = 1002x668 scaled.
# Blackrock Spire: every level shows the whole spire, the same outline (traced by hand on the 1024x683 picture)
SPIRE = [(272, 120), (400, 115), (419, 88), (520, 88), (528, 109), (584, 99), (592, 192), (632, 184), (640, 168), (688, 168), (704, 192), (704, 480), (688, 496), (688, 544), (672, 552), (656, 576), (584, 584), (584, 608), (544, 616), (528, 552), (464, 552), (432, 560), (424, 616), (360, 624), (352, 560), (384, 528), (336, 509), (336, 464), (296, 448), (280, 384), (256, 320), (256, 224), (275, 192)]

MAPS = {
    "213": dict(src="_tools/publish/RFC_Blizzard.png", w=1002, h=668,
                keep=(238, 30, 785, 640), drop=[(30, 20, 600, 115)]),
    "279": dict(src="_tools/sheets/Sheet1.blp", box=(1024, 2752, 1024, 683), w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(440, 20, 1002, 112), (60, 425, 430, 668)], rim=20,
                seeds=[(40, 320), (180, 70), (700, 140), (975, 110), (460, 400), (480, 640), (960, 620)]),
    "291": dict(src="_tools/publish/DM291_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(420, 0, 700, 82), (640, 0, 1002, 340)], rim=18,
                seeds=[(100, 300), (500, 200), (850, 550), (625, 420), (250, 600), (560, 645)]),
    "292": dict(src="_tools/publish/DM292_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(380, 0, 640, 72), (790, 390, 1002, 668)], blue=0.44, rim=8),
    "310": dict(src="_tools/publish/SFK310_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(240, 15, 770, 92), (752, 80, 1002, 668)], light=320, rim=8, fill=40, bluefloor=0.62,
                seeds=[(150, 150), (500, 180), (450, 560), (60, 640)]),
    "316": dict(src="_tools/publish/SFK316_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(240, 15, 770, 92), (30, 150, 330, 340), (650, 95, 1002, 300)], edge=20,
                seeds=[(150, 400), (250, 150), (850, 500), (600, 160), (300, 630), (900, 630)]),
    "315": dict(src="_tools/publish/SFK315_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(240, 15, 770, 78), (240, 15, 590, 92), (30, 140, 375, 530)], edge=20,
                seeds=[(200, 600), (850, 500), (450, 150), (300, 100), (420, 640)]),
    "221": dict(src="_tools/publish/BFD221_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(255, 10, 800, 60), (255, 10, 440, 68), (490, 10, 800, 71), (255, 10, 335, 95), (720, 10, 815, 95), (695, 90, 1002, 668)], edge=20,
                seeds=[(150, 150), (430, 560), (450, 340), (60, 500), (300, 630), (560, 640), (560, 160), (200, 80), (600, 380)]),
    "222": dict(src="_tools/publish/BFD222_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(230, 10, 790, 105), (600, 90, 1002, 470), (790, 440, 1002, 515), (230, 465, 298, 530)], edge=20,
                seeds=[(150, 300), (500, 300), (250, 500), (500, 640), (550, 470), (900, 650), (250, 150)]),
    "223": dict(src="_tools/publish/BFD223_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(230, 10, 790, 100)], rim=20, close=21, wall=[(280, 626, 412, 662)],
                seeds=[(100, 300), (470, 200), (700, 550), (800, 300), (100, 600)]),
    "225": dict(src="_tools/publish/STK225_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 10, 710, 92)], edge=20,
                seeds=[(100, 400), (800, 600), (300, 600)]),
    "226": dict(src="_tools/publish/GNO226_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 10, 710, 92), (0, 90, 300, 668)], edge=20,
                seeds=[(850, 150), (800, 600), (500, 600), (600, 380), (350, 120)]),
    "227": dict(src="_tools/publish/GNO227_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 10, 710, 92), (100, 90, 525, 285)], edge=20,
                seeds=[(850, 150), (800, 620), (500, 600), (60, 120), (960, 640)]),
    "228": dict(src="_tools/publish/GNO228_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 10, 710, 92)], edge=20,
                seeds=[(850, 150), (800, 620), (100, 600), (440, 465), (650, 300)]),
    "229": dict(src="_tools/publish/GNO229_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 10, 710, 92), (570, 95, 1002, 470)], edge=20,
                seeds=[(850, 600), (100, 600), (380, 380), (500, 150)]),
    "301": dict(src="_tools/publish/RFK301_Blizzard.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(300, 10, 720, 72), (240, 10, 340, 100), (150, 455, 345, 668)], edge=20,
                seeds=[(500, 630), (900, 620), (100, 100), (880, 90), (520, 100), (60, 600)]),
    "302": dict(src="_tools/publish/local/302.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(230, 10, 770, 110), (80, 90, 222, 340), (80, 90, 300, 262), (140, 340, 200, 395), (660, 325, 705, 342), (790, 290, 1002, 505)], edge=20,
                seeds=[(100, 600), (500, 600), (900, 150), (500, 200), (900, 620)]),
    "303": dict(src="_tools/publish/local/303.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(0, 0, 175, 85), (160, 10, 560, 62), (240, 55, 425, 110), (380, 140, 412, 172), (540, 20, 640, 78), (465, 55, 495, 85), (585, 200, 770, 600)], edge=20,
                seeds=[(100, 600), (500, 600), (300, 250), (900, 300), (680, 400)]),
    "304": dict(src="_tools/publish/local/304.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(220, 10, 720, 100), (590, 0, 640, 30), (815, 225, 840, 250), (605, 642, 645, 668), (0, 90, 600, 668)], edge=20,
                seeds=[(900, 600), (500, 600), (900, 300)]),
    "305": dict(src="_tools/publish/local/305.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(290, 0, 800, 88), (560, 0, 800, 95), (370, 80, 435, 105), (0, 60, 380, 668)], edge=20, wall=[(538, 153, 585, 184)],
                seeds=[(800, 600), (300, 600), (800, 150), (500, 640)]),
    "300": dict(src="_tools/publish/local/300.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(320, 15, 725, 75), (250, 30, 345, 92), (370, 70, 392, 92), (590, 150, 615, 170), (700, 40, 800, 88), (640, 400, 1002, 668)], edge=20, wall=[(505, 177, 622, 185)],
                seeds=[(100, 300), (500, 620), (900, 150), (150, 600)]),
    "230": dict(src="_tools/publish/local/230.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(540, 55, 945, 125), (195, 365, 262, 392), (690, 110, 1002, 390), (715, 390, 1002, 668)], edge=20, wall=[(562, 404, 622, 411), (670, 458, 678, 512)],
                seeds=[(100, 300), (100, 600), (600, 150), (500, 620), (960, 640)]),
    "231": dict(src="_tools/publish/local/231.png", w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(600, 55, 945, 125), (0, 150, 380, 668)], edge=20,
                seeds=[(800, 600), (500, 620), (500, 150), (900, 300)]),
    "219": dict(src="_tools/publish/local/219.png", w=1002, h=668,
                keep=(40, 15, 895, 652), drop=[(595, 35, 880, 95), (810, 80, 880, 125)], edge=20, dense=0.18,
                wall=[(195, 78, 255, 135), (545, 585, 600, 660)]),
    # Santiago Reyes' maps (Forever-only dungeons): the cut-out only, his picture is never changed
    "3065": dict(src="_tools/sheets/Sheet1.blp", box=(0, 2752, 1024, 683), w=1002, h=668,
                keep=(6, 6, 996, 662), drop=[(270, 10, 795, 56), (30, 190, 252, 520), (795, 318, 1002, 600), (660, 600, 1002, 668)],
                edge=20, wall=[(262, 55, 802, 60)], shade=(205, (185, 55, 895, 400)),
                seeds=[(100, 100), (930, 150), (100, 600), (600, 645), (300, 640)]),
    "2959": dict(src="_tools/sheets/Sheet1.blp", box=(0, 1368, 1024, 683), w=1002, h=668,
                keep=(280, 30, 765, 664), drop=[(625, 55, 1002, 105)], edge=20),
    "2959_2": dict(src="_tools/sheets/Sheet1.blp", box=(1024, 1368, 1024, 683), w=1002, h=668,
                keep=(150, 50, 810, 610), drop=[(70, 50, 520, 125)], edge=20, wall=[(168, 548, 222, 598)]),
    "2970": dict(src="_tools/sheets/Sheet4.blp", box=(2048, 0, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(120, 175), (160, 155), (230, 155), (255, 180), (262, 262), (310, 255), (340, 200), (420, 185), (450, 150),
                      (460, 115), (500, 95), (580, 92), (650, 100), (690, 125), (690, 165), (740, 215), (800, 225), (850, 232),
                      (900, 240), (940, 275), (965, 320), (960, 390), (940, 420), (890, 432), (800, 430), (750, 450), (720, 490),
                      (714, 540), (700, 600), (660, 620), (600, 625), (480, 620), (430, 600), (420, 560), (400, 510), (360, 500),
                      (300, 505), (240, 510), (170, 498), (132, 460), (100, 420), (95, 350), (105, 300), (110, 230)]),
    "2998": dict(src="_tools/sheets/Sheet1.blp", box=(0, 2060, 1024, 683), w=1002, h=668,
                keep=(20, 90, 990, 640), drop=[], green=0.97, grey=30,
                inside=[(500, 330), (763, 342)], wall=[(862, 150, 922, 212), (880, 205, 945, 295), (700, 195, 850, 290), (58, 295, 115, 345), (65, 240, 108, 300)]),
    "2999": dict(src="_tools/sheets/Sheet1.blp", box=(1024, 2060, 1024, 683), w=1002, h=668,
                keep=(285, 84, 775, 630), drop=[], edge=20,
                wall=[(380, 86, 750, 90), (303, 150, 308, 470), (741, 110, 746, 420), (333, 462, 343, 492), (343, 485, 358, 505), (355, 500, 380, 520)]),
    "3039": dict(src="_tools/sheets/Sheet4.blp", box=(3072, 0, 1024, 683), w=1002, h=668,
                keep=(180, 50, 800, 640), drop=[(690, 420, 830, 640)], green=0.85, grey=40,
                wall=[(288, 518, 450, 611), (181, 523, 240, 587), (494, 445, 587, 548), (616, 54, 773, 156), (714, 210, 778, 303)]),
    "2974_2": dict(src="_tools/sheets/Sheet4.blp", box=(2048, 1368, 1024, 683), w=1002, h=668, keep=(150, 90, 880, 560), drop=[], light=300, walls=0.6, rim=22),
    "2974_3": dict(src="_tools/sheets/Sheet4.blp", box=(3072, 1368, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(60, 400), (80, 370), (150, 355), (230, 330), (270, 320), (320, 300), (340, 270), (330, 215), (350, 180), (380, 165),
                      (380, 125), (420, 115), (440, 135), (450, 105), (530, 85), (600, 100), (665, 150), (720, 215), (720, 290), (680, 320),
                      (600, 338), (530, 330), (480, 310), (440, 330), (410, 360), (400, 400), (380, 440), (340, 470), (330, 520), (370, 560),
                      (380, 600), (360, 640), (330, 676), (270, 676), (230, 640), (170, 610), (140, 560), (110, 500), (70, 450)]),
    "2974_4": dict(src="_tools/sheets/Sheet4.blp", box=(2048, 2052, 1024, 683), w=1002, h=668, keep=(335, 60, 900, 630), drop=[(330, 55, 550, 125), (530, 320, 820, 370), (300, 470, 405, 668)], light=280, walls=0.5, close=11, rim=22),
    "2974_5": dict(src="_tools/sheets/Sheet4.blp", box=(3072, 2052, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(415, 115), (445, 120), (440, 175), (470, 215), (510, 200), (560, 185), (605, 185), (645, 195), (690, 200), (712, 225),
                      (700, 258), (660, 268), (620, 272), (585, 300), (565, 330), (570, 365), (605, 390), (620, 430), (620, 480), (612, 515),
                      (610, 580), (592, 608), (555, 605), (535, 575), (538, 525), (480, 535), (400, 550), (355, 548), (352, 522), (390, 500), (430, 462), (445, 452),
                      (520, 455), (545, 432), (530, 405), (490, 380), (440, 350), (398, 300), (382, 235), (383, 160)]),
    "2974_6": dict(src="_tools/sheets/Sheet4.blp", box=(2048, 2736, 1024, 683), w=1002, h=668, keep=(300, 100, 830, 545), drop=[], dark=225, close=15),
    "2974": dict(src="_tools/sheets/Sheet4.blp", box=(3072, 684, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(225, 120), (290, 110), (350, 130), (400, 160), (450, 200), (500, 190), (560, 200), (600, 190), (650, 195), (700, 190),
                      (750, 200), (760, 250), (780, 290), (840, 300), (880, 320), (880, 380), (840, 400), (780, 410), (760, 450), (780, 520),
                      (790, 580), (760, 620), (700, 640), (600, 640), (520, 620), (470, 560), (420, 530), (330, 530), (260, 520), (220, 530),
                      (180, 540), (140, 520), (120, 470), (140, 400), (150, 320), (200, 300), (225, 250), (220, 180)]),
    "2994": dict(src="_tools/sheets/Sheet4.blp", box=(2048, 684, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(69, 160), (96, 64), (192, 40), (304, 32), (424, 40), (512, 48), (592, 40), (672, 48), (720, 96), (736, 176), (744, 256),
                      (752, 384), (736, 432), (744, 552), (592, 552), (544, 560), (416, 632), (352, 640), (288, 632), (208, 560), (128, 528),
                      (80, 464), (69, 416)]),
    "3001": dict(src="_tools/sheets/Sheet4.blp", box=(1024, 2736, 1024, 683), w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(60, 40), (200, 40), (250, 110), (330, 80), (420, 60), (500, 100), (560, 120), (620, 140), (700, 120), (760, 150),
                      (800, 200), (880, 230), (930, 300), (945, 380), (925, 460), (930, 560), (960, 610), (880, 630), (800, 610), (720, 590),
                      (660, 560), (600, 520), (560, 510), (480, 545), (410, 535), (380, 470), (330, 430), (280, 400), (220, 420), (180, 470),
                      (120, 460), (80, 400), (25, 300), (25, 230), (40, 120)]),
    "280": dict(src="_tools/publish/local/280.png", w=1002, h=668, keep=(100, 20, 800, 640), drop=[(579, 10, 850, 72), (690, 70, 1002, 330), (625, 232, 705, 326), (715, 322, 748, 348), (118, 295, 142, 320)], edge=20, close=19, wall=[(128, 335, 136, 445)]),
    "281": dict(src="_tools/publish/local/281.png", w=1002, h=668, keep=(80, 10, 610, 645), drop=[(318, 25, 630, 90)], edge=20, close=19),
    "220": dict(src="_tools/publish/local/220.png", w=1002, h=668, keep=(180, 58, 800, 630), drop=[], light=320, rim=8),
    "242": dict(src="_tools/publish/local/242.png", w=1002, h=668, keep=(170, 78, 745, 660), drop=[(170, 78, 350, 215)], edge=20, wall=[(388, 88, 396, 140), (374, 135, 384, 185), (363, 180, 373, 282)]),
    "243": dict(src="_tools/publish/local/243.png", w=1002, h=668, keep=(330, 10, 985, 660), drop=[(100, 15, 500, 80)], edge=20, wall=[(615, 40, 768, 140)]),
    "235": dict(src="_tools/publish/local/235.png", w=1002, h=668, keep=(195, 85, 825, 635), drop=[(440, 80, 890, 405)], edge=20, close=19),
    "236": dict(src="_tools/publish/local/236.png", w=1002, h=668, keep=(105, 75, 975, 628), drop=[], edge=20),
    "237": dict(src="_tools/publish/local/237.png", w=1002, h=668, keep=(248, 56, 652, 618), drop=[], edge=20),
    "238": dict(src="_tools/publish/local/238.png", w=1002, h=668, keep=(95, 38, 888, 600), drop=[(560, 555, 888, 600)], edge=20, wall=[(240, 572, 520, 580), (740, 225, 768, 300)]),
    "239": dict(src="_tools/publish/local/239.png", w=1002, h=668, keep=(55, 50, 985, 592), drop=[(410, 30, 970, 95), (560, 335, 960, 640)], edge=20),
    "240": dict(src="_tools/publish/local/240.png", w=1002, h=668, keep=(235, 40, 745, 645), drop=[(235, 20, 745, 58), (235, 40, 445, 95)], edge=20, close=19, wall=[(470, 56, 720, 62)]),
    "250": dict(src="_tools/publish/local/250.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "251": dict(src="_tools/publish/local/251.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "252": dict(src="_tools/publish/local/252.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "253": dict(src="_tools/publish/local/253.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "254": dict(src="_tools/publish/local/254.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "255": dict(src="_tools/publish/local/255.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[], poly=SPIRE),
    "306": dict(src="_tools/publish/local/306.png", w=1002, h=668, keep=(205, 190, 880, 520), drop=[], edge=20),
    "307": dict(src="_tools/publish/local/307.png", w=1002, h=668, keep=(225, 10, 650, 650), drop=[(566, 565, 1002, 640)], light=320, rim=8, add=[(478, 16, 516, 80)]),
    "308": dict(src="_tools/publish/local/308.png", w=1002, h=668, keep=(140, 64, 985, 625), drop=[(140, 64, 270, 80), (600, 64, 700, 76)], edge=20),
    "309": dict(src="_tools/publish/local/309.png", w=1002, h=668, keep=(350, 15, 860, 645), drop=[(150, 25, 560, 80), (550, 15, 640, 90)], light=320, rim=8, add=[(360, 427, 462, 640), (382, 367, 500, 430)]),
    "317": dict(src="_tools/publish/local/317.png", w=1002, h=668, keep=(0, 0, 1002, 668), drop=[],
                poly=[(280, 130), (330, 105), (400, 100), (450, 72), (560, 68), (680, 68), (760, 58), (840, 88), (920, 150), (955, 200),
                      (955, 260), (905, 300), (840, 380), (770, 420), (720, 440), (705, 510), (770, 520), (775, 585), (700, 615), (640, 615),
                      (585, 585), (585, 515), (540, 495), (505, 460), (500, 370), (460, 330), (380, 310), (330, 290), (300, 300), (275, 320),
                      (265, 400), (270, 440), (300, 520), (260, 540), (240, 590), (180, 590), (170, 540), (200, 505), (195, 420), (180, 370),
                      (130, 370), (100, 410), (50, 410), (25, 370), (25, 320), (70, 315), (110, 330), (160, 320), (200, 300), (210, 230),
                      (240, 190), (270, 160)]),
    "318": dict(src="_tools/publish/local/318.png", w=1002, h=668, keep=(320, 20, 860, 655), drop=[(320, 505, 440, 600)], edge=20),
    "311": dict(src="_tools/publish/local/311.png", w=1002, h=668, keep=(250, 25, 665, 560), drop=[], light=320, rim=8),
    "312": dict(src="_tools/publish/local/312.png", w=1002, h=668, keep=(400, 60, 780, 630), drop=[(380, 455, 405, 640)], light=320, rim=8, fill=30),
    "313": dict(src="_tools/publish/local/313.png", w=1002, h=668, keep=(315, 155, 670, 625), drop=[(315, 545, 445, 645)], light=320, rim=8),
    "314": dict(src="_tools/publish/local/314.png", w=1002, h=668, keep=(315, 140, 670, 570), drop=[], edge=20),
}

def square(alpha, w, h):
    # the mask (512x256 over a w x h map) as a square of the longer side, the map in its middle
    img = Image.fromarray(np.clip(alpha, 0, 255).astype(np.uint8)).resize((w, h), Image.BILINEAR)
    side = max(w, h)
    sq = Image.new("L", (side, side), 0)
    sq.paste(img, ((side - w) // 2, (side - h) // 2))
    return np.array(sq.resize((512, 512), Image.LANCZOS)).astype(float)

def save_mask(alpha, path):
    a = alpha.astype(np.uint8)
    rgba = np.dstack([a, a, a, a])  # white where shown; alpha = mask (rgb too, whichever the game reads)
    Image.fromarray(rgba, "RGBA").save(path)

def pieces(mask, n):
    # the separate pieces of mask larger than n pixels, one by one
    lab = Image.fromarray((mask * 255).astype(np.uint8)).copy(); arr = np.array(lab)
    h, w = mask.shape
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if arr[y, x] == 255:
                ImageDraw.floodfill(lab, (x, y), 100); arr = np.array(lab); comp = arr == 100
                if comp.sum() > n: yield comp
                arr[comp] = 50; lab = Image.fromarray(arr).copy()

def big(mask, n):
    # the pieces of mask larger than n pixels
    # (.copy(): flood fill does nothing on an image made straight from an array)
    lab = Image.fromarray((mask * 255).astype(np.uint8)).copy(); arr = np.array(lab); out = np.zeros_like(mask)
    h, w = mask.shape
    for y in range(0, h, 4):
        for x in range(0, w, 4):
            if arr[y, x] == 255:
                ImageDraw.floodfill(lab, (x, y), 100); arr = np.array(lab); comp = arr == 100
                if comp.sum() > n: out |= comp
                arr[comp] = 50; lab = Image.fromarray(arr).copy()
    return out

def grow(mask, r):
    # mask widened by r pixels, roundish (square and cross steps in turn = an octagon, no box corners)
    out = mask.copy()
    for i in range(r):
        g = out.copy()
        g[1:, :] |= out[:-1, :]; g[:-1, :] |= out[1:, :]; g[:, 1:] |= out[:, :-1]; g[:, :-1] |= out[:, 1:]
        if i % 2:
            g[1:, 1:] |= out[:-1, :-1]; g[:-1, :-1] |= out[1:, 1:]; g[1:, :-1] |= out[:-1, 1:]; g[:-1, 1:] |= out[1:, :-1]
        out = g
    return out

def cave(m):
    src = Image.open(os.path.join(ROOT, m["src"])).convert("RGB")
    if "box" in m:
        x, y, bw, bh = m["box"]
        src = src.crop((x, y, x + bw, y + bh)).resize((m["w"], m["h"]), Image.LANCZOS)
    src = src.crop((0, 0, m["w"], m["h"]))
    if "poly" in m:
        # no line, colour or texture tells the dungeon from the parchment (The Drowned City's soft water): an outline
        # traced by hand on the 1024x683 picture, scaled to w x h
        sx, sy = m["w"] / 1024, m["h"] / 683
        img = Image.new("L", (m["w"], m["h"]), 0)
        ImageDraw.Draw(img).polygon([(x * sx, y * sy) for (x, y) in m["poly"]], fill=255)
        return finish(np.array(img) > 0, m)
    bl = np.array(src.filter(ImageFilter.GaussianBlur(3))).astype(float)
    R, G, B = bl[..., 0], bl[..., 1], bl[..., 2]
    # the cave's rim is darker / redder than the parchment around it
    cand = ((R + G + B) < m.get("dark", 255)) | (G / np.maximum(R, 1) < 0.66)
    if "edge" in m:  # a thin outline on parchment that is darker in places (e.g. Blackfathom Deeps): darker than the area around
        wide = np.array(src.filter(ImageFilter.GaussianBlur(12))).astype(float).sum(2)
        cand = (wide - np.array(src.filter(ImageFilter.GaussianBlur(2))).astype(float).sum(2)) > m["edge"]
    keep = np.zeros_like(cand)
    x0, y0, x1, y1 = m["keep"]; keep[y0:y1, x0:x1] = True
    for (a, b, c, d) in m["drop"]: keep[b:d, a:c] = False
    cand &= keep
    if "dense" in m:
        # no outline at all, a field of drawn strokes (Zul'Farrak's dunes): where the strokes lie thick, holes filled
        d = np.array(Image.fromarray((cand * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))).astype(float) / 255
        out = d > m["dense"]
        for (a, b, c, e) in m.get("wall", []): out[b:e, a:c] = True  # rooms at the field's edge
        return finish(big(holes_filled(big(out, 3000), m.get("seeds", [])), 3000), m)
    if "green" in m:
        # outdoors among drawn mountains (Excavation Site): the green valleys (greener than the parchment) and the grey
        # lake (little colour, light), gaps closed, holes filled; wall = boxes that are surely in (the entrance)
        grey = ((np.max(bl, 2) - np.min(bl, 2)) < m.get("grey", 0)) & ((R + G + B) > 200)
        out = ((G / np.maximum(R, 1) > m["green"]) | grey) & keep
        k = m.get("close", 25)
        out = np.array(Image.fromarray((out * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.MinFilter(k))) > 0
        for (a, b, c, e) in m.get("wall", []): out[b:e, a:c] = True
        rim = np.array(Image.fromarray((cand * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7)))
        for (sx, sy) in m.get("inside", []):  # a lake shut in by its dark shore: everything the point reaches
            pad = Image.fromarray(rim).copy(); ImageDraw.floodfill(pad, (sx, sy), 77)
            out |= grow(np.array(pad) == 77, 4)
        return finish(big(holes_filled(big(out, 3000), m.get("seeds", [])), 3000), m)
    for (a, b, c, d) in m.get("wall", []): cand[b:d, a:c] = True  # where the cave runs off the picture: shut it
    if "shade" in m:  # a softly shaded cave (no line round it, e.g. Hall of Thanes): darker than t, inside box
        t, (a, b, c, d) = m["shade"]
        dk = np.array(src.filter(ImageFilter.GaussianBlur(6))).astype(float).sum(2) < t
        box = np.zeros_like(dk); box[b:d, a:c] = True
        cand |= dk & box
    if "blue" in m:
        # a cave of water and light rock (no dark rim all round, e.g. Ironclad Cove): what is bluer than the parchment
        bluish = (B / np.maximum(R, 1) > m["blue"]) & keep
        img = Image.fromarray((bluish * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.MinFilter(11))
        out = holes_filled(big(np.array(img) > 0, 3000))
        return finish(grow(out, m.get("rim", 0)) if m.get("rim") else out, m)
    if "light" in m:
        # stone floors lighter than the parchment, thin walls (e.g. Shadowfang Keep): the floors, gaps closed, plus the walls
        lit = (((R + G + B) > m["light"]) | (B / np.maximum(R, 1) > m.get("bluefloor", 9))) & keep
        k = m.get("close", 7)
        img = Image.fromarray((lit * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.MinFilter(k))
        # a floor is walled in (dark lines round it, doors apart); a light patch of parchment is not
        dark = (R + G + B) < 280
        out = np.zeros_like(lit)
        for comp in pieces(np.array(img) > 0, 1000):
            ring = grow(comp, 5) & ~comp
            if dark[ring].mean() >= m.get("walls", 0.3): out |= comp
        if m.get("fill"):  # courtyards between the buildings: bays narrower than about 2*fill are filled
            r = m["fill"]
            out = ~grow(~holes_filled(grow(out, r), m.get("seeds", [])), r) | out
        if m.get("reach"):  # darker floors next to the light ones: spread up to reach px, stopped by the dark outline
            kk = m.get("close", 7)
            wall = np.array(Image.fromarray((cand * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(kk)).filter(ImageFilter.MinFilter(kk))) > 0
            for i in range(m["reach"]):
                out = out | (grow(out, 1) & ~wall)
        out = big(holes_filled(out, m.get("seeds", [])), 3000)
        for (a, b, c, d) in m.get("add", []): out[b:d, a:c] = True  # rooms surely in that the floor test misses (Scholomance)
        return finish(grow(out, m.get("rim", 0)) if m.get("rim") else out, m)
    k = m.get("close", 11)  # gaps in the rim up to about this wide are closed
    img = Image.fromarray((cand * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.MinFilter(k))
    pad = Image.new("L", (img.width + 2, img.height + 2), 0); pad.paste(img, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)  # everything reached from outside = parchment
    for (sx, sy) in m.get("seeds", []):  # parchment shut in by the dark frame: filled from points known to be parchment
        if pad.getpixel((sx + 1, sy + 1)) == 0: ImageDraw.floodfill(pad, (sx + 1, sy + 1), 128)
    assert (np.array(pad) == 128).any()
    inside = np.array(pad)[1:-1, 1:-1] != 128
    if "rim" in m:
        # a dark parchment edge (frame) is not cave: keep only the dark band close to the cave's floors (light, shut in)
        floors = big(inside & ~(np.array(img) > 0), 1500)
        inside &= grow(floors, m["rim"])
        inside = holes_filled(inside, m.get("seeds", []))  # rock inside the cave far from any floor stays cave
    if m.get("fill"):  # floors between two walls left open at the corridors' ends (Blackmaw Hold): closed up to 2*fill wide
        r = m["fill"]
        inside = ~grow(~holes_filled(grow(inside, r), m.get("seeds", [])), r) | inside
    return finish(big(inside, 3000), m)  # keep only big pieces

def holes_filled(mask, seeds=()):
    # mask plus what the outside (and the parchment seeds) cannot reach
    h, w = mask.shape
    pad = Image.new("L", (w + 2, h + 2), 0)
    pad.paste(Image.fromarray((mask * 255).astype(np.uint8)), (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)
    for (sx, sy) in seeds:
        if pad.getpixel((sx + 1, sy + 1)) == 0: ImageDraw.floodfill(pad, (sx + 1, sy + 1), 128)
    return np.array(pad)[1:-1, 1:-1] != 128

def finish(out, m):
    mk = Image.fromarray((out * 255).astype(np.uint8))
    mk = mk.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.MaxFilter(9))  # no drips
    mk = mk.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(2))  # soft edge
    res = np.array(mk.resize((512, 256), Image.LANCZOS)).astype(float)
    assert 0.03 < (res > 128).mean() < 0.75, "the cave shape looks wrong: %.3f" % (res > 128).mean()
    return res

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    import sys
    for key, m in MAPS.items():
        if sys.argv[1:] and key not in sys.argv[1:]: continue  # only the maps named, if any
        c = cave(m)
        save_mask(square(c, m["w"], m["h"]), os.path.join(OUT, "Cave" + key + ".tga"))
        ys, xs = np.where(c > 20); h, w = c.shape
        pad = 0.01  # crop for Data/BlizzMaps.lua, a little room around the cave
        print(key, "crop = { %.3f, %.3f, %.3f, %.3f }" % (max(0, xs.min() / w - pad), max(0, ys.min() / h - pad),
              min(1, (xs.max() + 1) / w + pad), min(1, (ys.max() + 1) / h + pad)))
    print("ok")
