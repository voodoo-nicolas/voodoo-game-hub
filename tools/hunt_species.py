"""The Hunt (id sniper_hold): the body of every animal, as measurements. Read by hunt_beasts.py, which sculpts them.

All lengths are in shoulder heights (h = metres at the withers), so a deer and a moose share a build and differ in h.
Names, points, regions and habits live in the game (scripts/games/sniper_hold/sniper_hold_data.gd); this file is shape
and coat only. Colours are plain sRGB hex.

  L     shoulder to hip            cd/cw  chest depth / width      bd/bw  belly          hd/hw  rump      hh  height of the rump
  nl/na neck length / angle        n0/n1  neck radius low / high   hl/ha  head length / angle   hr/mr  skull / muzzle radius
  el/ew ear length / width, es = how far it leans out              lr/lf  upper / lower leg radius    paw  soft foot
  tl/tr/ta tail length, radius, angle; tuft                        horn = (kind, size, ...)
  pitch = the body stands up by so many degrees (kangaroos)
"""

DEER = dict(L=.84, cd=.45, cw=.27, bd=.41, bw=.29, hd=.38, hw=.26, hh=1.03, nl=.50, na=52, n0=.135, n1=.075,
	hl=.30, ha=-28, hr=.082, mr=.040, el=.17, ew=.055, es=48, lr=.062, lf=.022, foot=.028, paw=0,
	tl=.16, tr=.035, ta=-70, tuft=0, hump=0, mane=0, beard=0, pitch=0)
ANTE = dict(DEER, L=.84, cd=.43, cw=.26, nl=.46, na=55, hl=.27, el=.15, tl=.22, tr=.018)
BOVI = dict(DEER, L=1.02, cd=.58, cw=.38, bd=.55, bw=.44, hd=.47, hw=.36, hh=.97, nl=.36, na=14, n0=.21, n1=.135,
	hl=.36, ha=-42, hr=.115, mr=.075, el=.15, ew=.06, es=80, lr=.095, lf=.038, foot=.052, tl=.50, tr=.020, ta=-84, tuft=1)
CANI = dict(DEER, L=.84, cd=.45, cw=.28, bd=.35, bw=.26, hd=.36, hw=.25, hh=.98, nl=.32, na=34, n0=.155, n1=.120,
	hl=.34, ha=-12, hr=.105, mr=.042, el=.15, ew=.065, es=16, lr=.062, lf=.029, foot=.040, paw=1,
	tl=.52, tr=.062, ta=-66)
FELI = dict(CANI, L=1.04, cd=.42, cw=.28, bd=.36, bw=.27, hd=.40, hw=.27, nl=.27, na=26, n0=.135, n1=.115, hl=.25, ha=-14,
	hr=.120, mr=.068, el=.085, ew=.065, es=34, lr=.080, lf=.045, foot=.062, tl=.86, tr=.034, ta=-52)
BEAR = dict(CANI, L=1.02, cd=.60, cw=.46, bd=.58, bw=.50, hd=.56, hw=.46, hh=.96, nl=.28, na=8, n0=.24, n1=.17, hl=.36, ha=-20,
	hr=.165, mr=.070, el=.095, ew=.09, es=36, lr=.125, lf=.078, foot=.090, tl=.08, tr=.035, ta=-60)
PIGS = dict(DEER, L=.98, cd=.56, cw=.36, bd=.52, bw=.38, hd=.50, hw=.34, hh=.93, nl=.26, na=-2, n0=.22, n1=.17, hl=.50, ha=-28,
	hr=.150, mr=.062, el=.17, ew=.075, es=26, lr=.085, lf=.034, foot=.042, tl=.26, tr=.018, ta=-78, tuft=1)
HARE = dict(DEER, L=.95, cd=.58, cw=.42, bd=.62, bw=.46, hd=.74, hw=.52, hh=1.08, nl=.20, na=46, n0=.15, n1=.12, hl=.34, ha=-22,
	hr=.150, mr=.085, el=.62, ew=.080, es=12, lr=.090, lf=.045, foot=.052, paw=1, tl=.16, tr=.080, ta=10)
RODE = dict(HARE, L=1.02, cd=.66, cw=.50, bd=.70, bw=.54, hd=.68, hw=.50, hh=1.0, nl=.18, na=20, n0=.25, n1=.20, hl=.46, ha=-14,
	hr=.200, mr=.130, el=.10, ew=.06, es=30, lr=.110, lf=.050, foot=.060, tl=.03, tr=.03, ta=-40)
CAME = dict(DEER, L=.80, cd=.44, cw=.27, bd=.37, bw=.29, hd=.36, hw=.26, hh=1.0, nl=.66, na=66, n0=.120, n1=.070, hl=.26, ha=-10,
	hr=.074, mr=.044, el=.14, ew=.04, es=16, lr=.066, lf=.026, foot=.038, tl=.18, tr=.045, ta=-60)
HORS = dict(BOVI, L=.92, cd=.46, cw=.33, bd=.45, bw=.36, hd=.45, hw=.34, hh=1.0, nl=.50, na=42, n0=.170, n1=.105, hl=.40, ha=-46,
	hr=.105, mr=.060, el=.13, ew=.045, es=16, lr=.085, lf=.034, foot=.048, tl=.52, tr=.03)
ROOS = dict(DEER, L=.66, cd=.27, cw=.24, bd=.33, bw=.28, hd=.40, hw=.32, hh=.80, nl=.20, na=62, n0=.085, n1=.062, hl=.215, ha=-24,
	hr=.066, mr=.036, el=.17, ew=.050, es=24, lr=.110, lf=.030, foot=.036, paw=1, tl=.92, tr=.070, ta=-36, pitch=38)
CAPR = dict(ANTE, L=.88, cd=.52, cw=.34, bd=.50, bw=.36, hd=.44, hw=.32, hh=.99, nl=.38, na=46, n0=.155, n1=.100, hl=.29, ha=-32,
	hr=.090, mr=.050, el=.13, ew=.04, es=70, lr=.080, lf=.032, foot=.042, tl=.12, tr=.03, ta=-50)


def S(base, h, coat, **kw):
	d = dict(base)
	d.update(kw)
	d["h"] = h
	d["coat"] = coat
	return d


def C(base, belly=None, legs=None, face=None, muzzle=None, back=None, rump=None, horn="6b5a45", ear=None, mane=None, tail=None,
		pat="", pc="201810", ps=1.0, pa=1.0, nose="181412", foot="1c1814", eye="0c0806", chest=None):
	return dict(base=base, belly=belly or base, legs=legs or base, face=face or base, muzzle=muzzle or face or base, back=back or base,
		rump=rump, horn=horn, ear=ear or base, mane=mane or back or base, tail=tail or base, pat=pat, pc=pc, ps=ps, pa=pa, nose=nose, foot=foot, eye=eye,
		chest=chest)


SPECIES = {
	# ---- North America
	"jackrabbit": S(HARE, .30, C("a08a6c", "e8dfcf", ear="b89c78", back="85715a", tail="2a2420"), el=.80),
	"coyote": S(CANI, .58, C("a48c6c", "d9cdb8", legs="b48a5e", face="a97f55", muzzle="d6c9b4", back="6f6252", ear="b07a4c", tail="8a7860"), tr=.062),
	"whitetail": S(DEER, .95, C("a8713f", "efe6d6", legs="a06c40", face="94653c", muzzle="d8ccba", back="8c5a30", rump="f2ece0", tail="9a6235", horn="b79a72"), horn=("antler", .50, 4, .8)),
	"black_bear": S(BEAR, .90, C("1d1a19", face="231d1a", muzzle="8a6240", ear="1d1a19")),
	"elk": S(DEER, 1.45, C("b08a5c", "8a6a48", legs="4f3a28", face="4c3828", back="a88458", rump="e8d8b6", mane="42301f", tail="e0cda6", horn="9a7c55"), n0=.165, n1=.10, mane=.035, horn=("antler", .92, 6, .75), tl=.10),
	"moose": S(DEER, 1.95, C("3c2c21", "44342a", legs="8f8171", face="3a2a20", muzzle="5a463a", back="2e221a", horn="b8a27c"), L=.76, cd=.45, cw=.30, bd=.38, hd=.35, hh=.94, nl=.32, na=24, n0=.17, n1=.11, hl=.40, ha=-30, hr=.088, mr=.068, el=.14, hump=.07, beard=.13, horn=("palm", .62, 0, 1.0), tl=.05, lr=.07, lf=.025),
	"bison": S(BOVI, 1.80, C("6b4a2e", "3a281b", legs="2c1f16", face="241a13", back="7a5634", mane="35241a", tail="3a281b", horn="1e1a17"), L=.88, cd=.68, cw=.42, bd=.54, hd=.42, hh=.80, nl=.24, na=-20, n0=.27, n1=.19, hl=.33, ha=-55, hr=.140, mr=.075, hump=.14, mane=.055, beard=.16, horn=("bison", .19), tl=.30),
	"grizzly": S(BEAR, 1.08, C("6e4a2c", "553824", legs="3f2a1c", face="8a6540", muzzle="a07a50", back="916c42"), hump=.10, cd=.58),
	"red_wolf": S(CANI, .68, C("9a6a42", "dccbb0", legs="b0713e", face="a86a3c", muzzle="e4d8c4", back="54443a", ear="a85e30", tail="6a5442"), nl=.33),
	# ---- South America
	"viscacha": S(RODE, .26, C("7d766a", "e2dccd", face="35312d", muzzle="cfc7b6", back="6b645a"), el=.20, tl=.42, tr=.05, ta=-30),
	"peccary": S(PIGS, .48, C("4a453f", "5a544c", face="3f3a35", back="35312d", chest="c9bfa8"), hl=.44, tl=.05, L=.94, tusk=.05),
	"capybara": S(RODE, .55, C("8a5f3a", "a37a4e", face="7d5535", back="784f2e"), L=1.12, hl=.50, mr=.150),
	"brocket": S(DEER, .66, C("9c4a26", "c9946a", legs="4a2c1e", face="7a4a30", back="8a3f20", tail="f0e6d8"), hh=1.10, horn=("spike", .15)),
	"guanaco": S(CAME, 1.12, C("b8793f", "f2ead9", legs="e2cda8", face="6f6660", muzzle="8a8078", back="a96a35", chest="f2ead9")),
	"puma": S(FELI, .70, C("b98a5a", "efe3d0", face="b48252", muzzle="efe6d8", back="a37646", ear="8a6a4c", tail="a5764a")),
	"jaguar": S(FELI, .72, C("cc9447", "f4ead6", face="c48e46", muzzle="f0e6d4", back="b97f36", pat="rosette", pc="1a1310", ps=1.0), cd=.46, cw=.32, hr=.135, mr=.078, tl=.62, lr=.092),
	"tapir": S(PIGS, .95, C("4a3a2e", "5a483a", face="5a4838", muzzle="6e5a48", back="3a2d24", ear="cfc4b0"), hl=.42, na=14, nl=.28, hr=.13, mr=.05, snout=.11, el=.11, tl=.06, tuft=0, lr=.095, lf=.045, foot=.055),
	# ---- Europe
	"hare": S(HARE, .32, C("9a7a52", "efe6d6", face="a07e54", back="7d6242", ear="a8845a", tail="f2ece0")),
	"red_fox": S(CANI, .39, C("c2622a", "f2ebe0", legs="2c211c", face="c8662c", muzzle="f4eee6", back="b2561f", ear="2a201c", tail="c2622a"), tl=.86, tr=.105, ta=-46, el=.19, ew=.075, tip=1),
	"roe_deer": S(DEER, .70, C("a9632f", "e0c9a6", face="8a6a50", muzzle="e8dfd2", back="97551f", rump="f4eee0", horn="6a4f38"), hh=1.06, el=.20, horn=("roe", .27), tl=.02),
	"chamois": S(CAPR, .78, C("8a6a46", "b89a70", legs="2f241c", face="f0e6d2", back="4a3626", rump="e6d8bc", horn="1a1614", pat="mask", pc="2a1e18"), horn=("hook", .28), cd=.48, cw=.30),
	"wild_boar": S(PIGS, .88, C("4a3a2c", "4a3c30", legs="231c18", face="54442f", muzzle="6a5a48", back="2c231b"), mane=.040, tusk=.10),
	"red_deer": S(DEER, 1.22, C("965a30", "b89268", legs="7a5336", face="82583a", muzzle="b09c84", back="7d4826", rump="dcb888", mane="5a3a24", horn="6e5236"), n0=.165, n1=.105, mane=.030, horn=("antler", .80, 6, .8), tl=.12),
	"moose_eu": S(DEER, 1.85, C("483729", "5a483a", legs="a59683", face="44342a", muzzle="6a5648", back="36291f", horn="b09a76"), L=.76, cd=.45, cw=.30, bd=.38, hd=.35, hh=.94, nl=.32, na=24, n0=.17, n1=.11, hl=.40, ha=-30, hr=.088, mr=.068, el=.14, hump=.06, beard=.10, horn=("palm", .50, 0, 1.0), tl=.05, lr=.07, lf=.025),
	"wisent": S(BOVI, 1.85, C("6a4a30", "5a3e28", legs="38271b", face="3c2a1d", back="7a5738", mane="4c3524", horn="221c18"), L=.86, cd=.60, cw=.38, bd=.50, hd=.42, hh=.86, nl=.30, na=0, n0=.23, n1=.16, hl=.33, ha=-46, hr=.128, hump=.09, mane=.035, beard=.10, horn=("bison", .24)),
	"lynx": S(FELI, .62, C("b58c5e", "efe6d8", face="b08a60", muzzle="f0e8dc", back="9a744a", pat="spots", pc="2a1f18", ps=.8), hh=1.06, tl=.16, tr=.045, el=.15, L=.92, tufts=1, foot=.075, beard=.03),
	# ---- Russia
	"mountain_hare": S(HARE, .32, C("eef0f2", "ffffff", face="e6e6e6", back="e2e5e8", ear="d8d6d4", tail="ffffff"), el=.48),
	"wolf": S(CANI, .82, C("8f897f", "ddd8cc", legs="b7ab98", face="a09684", muzzle="e6e0d4", back="4c4844", ear="857866", tail="5c5650"), mane=.020),
	"boar_ru": S(PIGS, .98, C("55483c", "5a4e42", legs="241d19", face="6a5c4a", muzzle="786a58", back="352c25"), mane=.045, tusk=.11),
	"reindeer": S(DEER, 1.10, C("7d6a58", "cfc6b8", legs="4a3d33", face="5a4a3e", muzzle="b8aea0", back="68574a", rump="e8e2d6", mane="e4ddd0", horn="8a7050", chest="e4ddd0"), L=.90, cd=.47, nl=.42, na=30, n0=.150, n1=.10, beard=.07, horn=("rein", .85), foot=.045, tl=.10, lf=.027),
	"snow_sheep": S(CAPR, 1.02, C("8a7866", "ddd4c6", legs="4a3e35", face="a89a88", muzzle="d8d0c4", back="76644f", rump="ece6da", horn="b09468"), horn=("ram", .42)),
	"moose_ru": S(DEER, 2.05, C("33261d", "3c2e24", legs="7a6d60", face="30231b", muzzle="4c3b30", back="271c15", horn="c0aa84"), L=.76, cd=.46, cw=.31, bd=.39, hd=.35, hh=.94, nl=.32, na=24, n0=.18, n1=.11, hl=.40, ha=-30, hr=.088, mr=.068, el=.14, hump=.08, beard=.13, horn=("palm", .68, 0, 1.0), tl=.05, lr=.07, lf=.025),
	"brown_bear": S(BEAR, 1.20, C("5a3a22", "4a301e", legs="38251a", face="6e4a2e", muzzle="8a6644", back="6a4629"), hump=.09, cd=.60),
	"amur_leopard": S(FELI, .70, C("dcb070", "f6eedf", face="d8ac6c", muzzle="f4ecdf", back="d0a05c", pat="rosette", pc="1c1512", ps=.9), tl=.95, tr=.045),
	"muskox": S(BOVI, 1.35, C("3a2a1f", "2a1e17", legs="cfc2ac", face="33261d", muzzle="b8ac98", back="6a5440", horn="c0ac88"), L=.90, cd=.72, cw=.48, bd=.74, bw=.52, hd=.66, hw=.46, hh=.92, nl=.22, na=-8, n0=.27, n1=.20, hl=.30, ha=-50, hr=.135, hump=.07, mane=.05, beard=.14, horn=("boss", .30, 1), tl=.05, tuft=0),
	# ---- Asia
	"tolai_hare": S(HARE, .28, C("a8936e", "f0e8da", face="b09a74", back="8a7858", ear="b49c74", tail="201c1a"), el=.66),
	"muntjac": S(DEER, .50, C("a2582a", "e8d6bc", legs="6a3c22", face="b0642f", back="8c4a22", tail="f4ece0", pat="mask", pc="3a2418"), hh=1.10, cd=.48, cw=.30, el=.15, horn=("spike", .20), tl=.22),
	"sika": S(DEER, .92, C("a5622e", "e8d8c0", legs="8f5c36", face="8a6040", muzzle="c8b8a0", back="7a4420", rump="f4eee2", horn="8a6c48", pat="dots", pc="f6ecd8"), horn=("antler", .55, 4, .7)),
	"bharal": S(CAPR, .86, C("7f8790", "f0eeea", legs="2a2826", face="6a7078", muzzle="d8d6d2", back="6e7378", rump="f2f0ec", horn="5a544c", pat="flank", pc="241f1d"), horn=("sweep", .42)),
	"tahr": S(CAPR, .96, C("5f4230", "6a4c38", legs="35261d", face="3c2b21", back="4a3325", mane="8a6446", horn="2c2622"), mane=.075, beard=.06, horn=("back", .24), n0=.19),
	"nilgai": S(ANTE, 1.38, C("6a7078", "d8d4cc", legs="2e2b2a", face="4a4c50", muzzle="e0dcd4", back="5a5f66", chest="e8e4dc", horn="1c1a19"), L=.84, cd=.50, cw=.32, hh=.88, nl=.42, na=44, n0=.150, n1=.085, hl=.33, ha=-30, hump=.05, beard=.0, horn=("spike", .14), tl=.36, tuft=1, lr=.075, lf=.027),
	"tiger": S(FELI, .98, C("cf7a2c", "f6efe2", face="d08034", muzzle="f8f2e8", back="bb6822", ear="1c1512", pat="stripes", pc="17110e", ps=1.0), cd=.44, cw=.31, hr=.130, mr=.078, el=.075),
	"panda": S(BEAR, .80, C("ece6da", "f0ebe0", legs="161413", face="f2eee4", muzzle="e8e2d6", back="e6dfd2", ear="141211", chest="1a1716", pat="panda", pc="141211"), hr=.20, mr=.085, hl=.34, el=.11, ew=.105),
	# ---- Africa
	"cape_hare": S(HARE, .28, C("a48a64", "f0e8dc", face="ab9068", back="86704f", ear="ae946c", tail="1c1816"), el=.74),
	"springbok": S(ANTE, .78, C("c08448", "f8f4ec", legs="cc9a62", face="f6f0e6", muzzle="f4eee4", back="b07438", rump="fbf8f2", horn="241f1c", pat="flank", pc="4a2614"), horn=("lyre", .38), hh=1.04),
	"warthog": S(PIGS, .70, C("6f6057", "7a6b60", legs="4e433c", face="5a4c44", back="4e4038", mane="8a5a34"), hl=.58, hr=.17, mr=.085, mane=.050, tusk=.22, tl=.42, ta=72, cd=.48, bd=.46),
	"wildebeest": S(BOVI, 1.32, C("6a6660", "4e4a46", legs="7a6450", face="1c1917", back="5c5852", mane="161413", tail="161413", horn="2c2723", pat="thin", pc="35312e", ps=1.2), L=.82, cd=.50, cw=.30, bd=.40, bw=.31, hd=.36, hw=.28, hh=.90, nl=.40, na=22, n0=.165, n1=.105, hl=.42, ha=-52, hr=.090, mr=.070, mane=.040, beard=.13, horn=("gnu", .34), lr=.070, lf=.026, foot=.036, tl=.60, tr=.035),
	"zebra": S(HORS, 1.35, C("f2eee6", "f6f2ea", face="f0ece4", muzzle="2a2421", pat="zebra", pc="14110f", ps=1.0), mane=.030, crest=1),
	"kudu": S(ANTE, 1.42, C("8f7d68", "a08d76", legs="a9886a", face="6a574a", muzzle="d6cabb", back="7f6d5a", mane="e0d8ca", horn="4a3828", pat="thin", pc="f2ece0", ps=1.0), cd=.47, cw=.29, hump=.05, nl=.48, na=52, n0=.135, el=.21, ew=.085, es=60, beard=.09, horn=("spiral", .95), tl=.34),
	"cape_buffalo": S(BOVI, 1.52, C("2b2622", "322b27", legs="26211e", face="2e2824", back="221e1b", horn="4a4540"), L=1.02, cd=.62, cw=.44, el=.21, ew=.085, es=100, horn=("boss", .55, 1), hump=.03),
	"elephant": S(BOVI, 3.20, C("77706a", "716a64", legs="6f6862", face="7a736d", back="827a73", ear="766f69", horn="efe6d2", foot="8a8076"), L=.66, cd=.56, cw=.42, bd=.58, bw=.50, hd=.52, hw=.40, hh=.92, nl=.16, na=14, n0=.22, n1=.17, hl=.17, ha=-62, hr=.165, mr=.095, el=.34, ew=.22, es=62, lr=.115, lf=.082, foot=.092, tl=.40, tr=.014, trunk=1, col=1, horn=("tusk", .42)),
	"rhino": S(BOVI, 1.72, C("7a746c", "716b64", face="7d766e", back="847d74", horn="4a4038", foot="6a635b"), L=.98, cd=.60, cw=.44, bd=.60, bw=.50, hd=.52, hw=.42, hh=.98, nl=.30, na=-4, n0=.23, n1=.17, hl=.46, ha=-34, hr=.140, mr=.095, el=.13, ew=.06, es=22, lr=.125, lf=.080, foot=.092, col=1, hump=.05, tl=.32, horn=("rhino", .36)),
	"giraffe": S(CAME, 3.10, C("e2c48e", "efe0bf", legs="ecdcb8", face="d2ae78", muzzle="b89a70", back="dcbb80", horn="4a3626", pat="patches", pc="8a5226", ps=1.0), L=.44, cd=.31, cw=.19, bd=.26, bw=.19, hd=.24, hw=.16, hh=.88, nl=.66, na=62, n0=.095, n1=.046, hl=.19, ha=-24, hr=.044, mr=.028, el=.065, ew=.025, es=66, lr=.052, lf=.021, foot=.032, tl=.28, tr=.010, tuft=1, mane=.012, crest=1, horn=("knob", .055)),
	"lion": S(FELI, 1.08, C("c49a62", "e6d2ae", face="c49a62", muzzle="efe2cc", back="b98e58", mane="5a3a22", ear="a8804e", tail="c49a62"), cd=.45, cw=.31, hr=.135, mr=.080, mane=.085, tuft=1, tl=.80, tr=.025),
	# ---- Australia
	"rabbit": S(HARE, .19, C("8f7c62", "e6dccb", face="957f64", back="7a6850", tail="f4f0ea"), el=.42, ew=.085, hr=.18, L=.90),
	"wallaby": S(ROOS, .72, C("80705e", "d6c8b4", legs="54483e", face="6e5e50", muzzle="352c27", back="8a6a50", ear="4a3e36", tail="6a5c50")),
	"dingo": S(CANI, .58, C("c08648", "f0e4cf", legs="e6d3b2", face="c48a4c", muzzle="efe2cc", back="ab7238", ear="b87c40", tail="c08a50"), tr=.058),
	"kangaroo": S(ROOS, 1.35, C("a85c38", "ecdcc8", legs="c89a78", face="a4684a", muzzle="e4d6c6", back="984e2c", ear="a0705a", tail="b47a5a"), cw=.27),
	"camel": S(CAME, 1.90, C("b88a56", "a97c4a", legs="b48a5a", face="b48858", back="a67844", mane="7a5530", tail="7a5530", ear="a87c4c"), L=.70, cd=.44, cw=.27, bd=.40, bw=.31, hd=.34, nl=.52, na=30, n0=.120, n1=.075, hl=.27, ha=-6, hr=.078, mr=.050, el=.06, hump=.20, hx=-.02, lr=.064, lf=.030, foot=.055, tl=.28, tr=.014, tuft=1),
	"water_buffalo": S(BOVI, 1.65, C("3f3c3a", "46423f", legs="57504a", face="3c3936", muzzle="4c4743", back="35322f", horn="3a3531", chest="6a635c"), el=.19, ew=.075, es=86, horn=("crescent", .72)),
	"wombat": S(RODE, .32, C("6f5c48", "7a6852", face="6a5844", back="5e4d3c"), L=1.10, el=.11, es=30, hl=.42, hr=.22, mr=.13, lr=.13, lf=.085, foot=.09),
	"rock_wallaby": S(ROOS, .60, C("8a8076", "f4efe6", legs="c98a3c", face="7a7068", muzzle="cfc4b4", back="6e6258", ear="cf9040", tail="c98e40", pat="ringtail", pc="4a3020"), tr=.062),
}
