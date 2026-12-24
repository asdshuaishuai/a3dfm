///|
priv struct SceneMeta {
  index : Int32
  id : String
  code : String
  title : String
  tags : String
  summary : String
  animated : Bool
  play_length : Int32
  default_tick : Int32
  compare_tick : Int32
  still_samples : Int32
  still_aperture : Float
  still_focus : Float
  frame_scale : Float
  auto_quality : Bool
  // how many ticks a face of the scene probe keeps: one draws all six again whenever the
  // scene changes, six draws one face a tick (a structure reads the atlas itself and keeps one)
  indirect_stride : Int32
  hidden : Bool
}

///|
fn showcase_scenes() -> Array[SceneMeta] {
  [
    SceneMeta::{
      index: 0,
      id: "studio",
      code: "01",
      title: "静态构图与 PBR 材质",
      tags: "GGX · 清漆 · 天空辐照度 · 软影",
      summary: "影棚展台上的金属度与粗糙度矩阵、清漆陶瓷与低镜面哑光体，采用解析天空积分环境光与 PCSS 软阴影。",
      animated: false,
      play_length: 1,
      default_tick: 0,
      compare_tick: 0,
      still_samples: 16,
      still_aperture: 0.0F,
      still_focus: 5.5F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 1,
      id: "lens",
      code: "02",
      title: "镜头语言与薄透镜景深",
      tags: "360° 环绕 · 近景 · 焦距 · 薄透镜 DoF · Bloom",
      summary: "相机绕着金环透镜环绕一整圈，再俯身到透镜正下方看近景；纵深陈列的光学柱阵与远景自发光散景光点，播放中带薄透镜景深（光圈 0.10、对焦 2.5），整章按两倍尺寸超采样，支持一键 32 样本薄透镜景深静帧累积。",
      animated: true,
      play_length: 720,
      default_tick: 0,
      compare_tick: 90,
      still_samples: 32,
      still_aperture: 0.055F,
      still_focus: 4.8F,
      frame_scale: 2.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 2,
      id: "forge",
      code: "03",
      title: "程序化建模与烘焙填色",
      tags: "Lathe · Tube · SDF · 烘焙 AO · 扩散填色",
      summary: "完全由引擎程序化建模生成的旋成器皿、斜接弯管、布尔雕刻与浮雕台座，叠加 BVH 烘焙 AO、边缘保持扩散填色与视差凹凸贴图。",
      animated: true,
      play_length: 240,
      default_tick: 30,
      compare_tick: 60,
      still_samples: 16,
      still_aperture: 0.02F,
      still_focus: 5.2F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 3,
      id: "gallery",
      code: "04",
      title: "多灯投影、折射与 SSR 镜面",
      tags: "3 补光阴影 · 透射吸收 · SSR 锥采样 · SSAO",
      summary: "暗调建筑光廊中的 3 盏可移动投影补光、透射折射与深度吸收玻璃雕塑、粗糙度锥采样镜面地板与镂空光栅。",
      animated: true,
      play_length: 240,
      default_tick: 40,
      compare_tick: 80,
      still_samples: 16,
      still_aperture: 0.025F,
      still_focus: 6.0F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 4,
      id: "orrery",
      code: "05",
      title: "确定性时间结构",
      tags: "层级变换 · 5 类轨道 · 相对叠加 · 可重放",
      summary: "机械天文浑天仪：父子层级联动关键帧、椭圆轨道、阻尼弹簧脉冲、循环噪声与相对微颤轨道，任意 tick 精确闭式求值。",
      animated: true,
      play_length: 240,
      default_tick: 0,
      compare_tick: 120,
      still_samples: 16,
      still_aperture: 0.02F,
      still_focus: 6.4F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 5,
      id: "physics",
      code: "06",
      title: "碰撞粒子与状态时间",
      tags: "声明式碰撞体 · 弹跳休眠 · 散点场 · Checkpoint",
      summary: "阶梯物理机关台：碰撞粒子在静/动盒球碰撞体间弹跳、摩擦减速休眠，并由散点场实时扩散出薄雾，支持物理规则一键检测。",
      animated: true,
      play_length: 300,
      default_tick: 90,
      compare_tick: 160,
      still_samples: 16,
      still_aperture: 0.02F,
      still_focus: 6.5F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 6,
      id: "atmosphere",
      code: "07",
      title: "程序化体积与大气追光",
      tags: "3D 噪声密度场 · 4 八度多次散射 · 半分辨率上采样",
      summary: "舷窗视角俯瞰大域层积云海：48³ 可平铺噪声纹理驱动体积步进，叠加多次散射、体积内大气透视与黎明到黄昏三轨追光。",
      animated: true,
      play_length: 240,
      default_tick: 30,
      compare_tick: 120,
      still_samples: 16,
      still_aperture: 0.0F,
      still_focus: 8.0F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 7,
      id: "atrium",
      code: "08",
      title: "终章 · 时空光追中庭",
      tags: "全链路综合 · 动态水池 SSR · 体积晨雾 · 32spp DoF",
      summary: "汇集天空大气、横扫软影、3 盏投影补光、动态涟漪反射水池、折射棱柱、碰撞飞沫与体积晨雾的综合时空建筑中庭，支持 32 样本类光追静帧。",
      animated: true,
      play_length: 300,
      default_tick: 60,
      compare_tick: 120,
      still_samples: 32,
      still_aperture: 0.038F,
      still_focus: 6.2F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 8,
      id: "solar",
      code: "09",
      title: "太阳系天体系统",
      tags: "开普勒轨道 · IAU 自转极 · 金星逆向自转 · 巨行星环",
      summary: "开普勒方程驱动的太阳系模型，行星相位取 2026 年 12 月（轨道距离按幂律压缩）：行星沿焦点在太阳的椭圆逆时针公转；自转轴取 IAU 真实自转极——金星 178.8°、天王星 97.7°、冥王星 112.8°，从黄道北极上方看顺时针转动（逆向自转），卫星潮汐锁定。水星与金星按真实自转/公转周期比呈现，其余行星的自转按真实比例统一放慢 176.6 倍以便观察；运镜每圈会降至金星上方俯视其逆向自转。含四大巨行星环系与 660 颗小行星带。",
      animated: true,
      play_length: 972,
      default_tick: 45,
      compare_tick: 120,
      still_samples: 32,
      still_aperture: 0.032F,
      still_focus: 14.2F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 9,
      id: "assembly",
      code: "10",
      title: "机械臂自动化封装产线",
      tags: "真实厂房 · 4 轴 IK 机械臂 · 双轨流水线 · 安全围栏 · 2× 分辨率",
      summary: "工业自动化封装产线：标准化厂房内，4 轴逆运动学机械臂与气动平行夹爪把进料线上的产品模块装入纸箱，经龙门封箱与激光扫码后由出料线送往出货区；安全围栏、三色安灯、HMI 控制柜、托盘货架与高棚灯按真实车间布置。本章以 2 倍内部分辨率渲染，并默认按帧时间自动选择质量档。",
      animated: true,
      play_length: 360,
      default_tick: 86,
      compare_tick: 86,
      still_samples: 16,
      still_aperture: 0.022F,
      still_focus: 6.5F,
      frame_scale: 2.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 10,
      id: "pelican",
      code: "11",
      title: "西海岸 · 鹈鹕骑车",
      tags: "程序化蒙皮角色 · 羽毛皮肤贴图集 · 蹬车逆运动学 · 长焦跟拍",
      summary: "太平洋海岸公路：一只系红领巾的鹈鹕蹬着青色巡航车，车篮里带着两条鱼。鹈鹕是一张逐 tick 由姿态函数重算的蒙皮网格：圆躯干、S 形粗颈、会眨眼的大眼、长喙与下垂喉囊、层叠覆羽、攥住车把的翼尖和踩在踏板上的蹼足；羽毛、喙、喉囊、领巾与眼睛画在同一张程序化皮肤贴图集（颜色、法线、粗糙度）上。双腿按两连杆逆运动学蹬车，车轮与曲柄随之转动，围巾随踏频飘动，鹈鹕会眨眼、回头看镜头、张嘴鸣叫；世界沿环岛地形向后滚动，长焦镜头跟随拍摄。",
      animated: true,
      play_length: 720,
      default_tick: 180,
      compare_tick: 180,
      still_samples: 16,
      still_aperture: 0.03F,
      still_focus: 5.0F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 11,
      id: "blackhole",
      code: "12",
      title: "黑洞 · 史瓦西时空",
      tags: "时空结构 · 零测地线引力透镜 · 光子环 · ISCO 吸积盘 · 相对论增束 · 透镜后面的场景几何",
      summary: "通过时空结构渲染出来的黑洞：spaceTime 在载体上放一段史瓦西度规的不平直空间，每个像素的光线沿零测地线积分，背景是场景自己的星场，被弯成爱因斯坦环；终止于视界的光线什么都没带回来，那就是阴影（2.598 倍视界半径）。celestial 在同一位载体上放天体物质：吸积盘自最内稳定圆轨道（3 倍视界半径）起按开普勒速率转动，远侧的像弯到阴影上下，迎面一侧因相对论多普勒增束与引力红移而更亮更蓝，按普朗克黑体谱着色。场景自己的几何也穿过结构：一圈只发光的细柱立在盘外的赤道面里，相机巡游时每根都被带过结构的正后方，在那里被弯成贴着阴影的弧，正后方的那一根挤成环；转到结构前方的柱子照直画在盘的前面。",
      animated: true,
      play_length: 2160,
      default_tick: 540,
      // compared where the posts stand behind the structure: the frame then holds the lensed geometry too
      compare_tick: 2000,
      still_samples: 16,
      still_aperture: 0.0F,
      still_focus: 8.0F,
      frame_scale: 1.25F,
      auto_quality: true,
      indirect_stride: 1,
      hidden: false,
    },
    SceneMeta::{
      index: 12,
      id: "city",
      code: "13",
      title: "暮光港湾 · 浮光之城",
      tags: "活着的幻想城市 · 街区灯火 · 提灯的居民 · 帆船 · 海雾 · 浮空岛与瀑布",
      summary: "黄昏时分的幻想港湾，一座活着的城：窗里的灯按街区一阵阵亮起、熄灭，提灯的居民在步道和栈桥上走，帆船沿着航线进出，吊车甩着货箱，烟囱冒着烟，灯塔的光束一圈圈扫过；天色在一个循环里从黄昏走到深夜再回来。三层台地上的小城沿着山坡一直叠到山顶的城堡，海雾贴着水面漂，三座浮空岛悬在城里，最大的一座垂下一条瀑布，远处的山上还有几座。所有东西都由引擎的通用机制搭成——地面是一张高度场，房屋、塔、树和船是程序化网格，不会动的那部分按材质合并成少量网格，窗、瓦和瀑布是这里写出来的贴图；会动的都在轨道或发射器上，1440 tick 后回到原处。",
      animated: true,
      play_length: 1440,
      default_tick: 300,
      compare_tick: 300,
      still_samples: 16,
      still_aperture: 0.5F,
      still_focus: 18.0F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 13,
      id: "yggdrasil",
      code: "14",
      title: "黑龙尼德霍格与世界之树",
      tags: "蒙皮的龙 · 世界之树 · 根源之井 · 扩散填充的树冠 · 符文 · 拉塔托斯克",
      summary: "世界之树从根源之井里长出来，树冠是一片扩散出来的场；黑龙尼德霍格盘在树根上啃噬树干，符文绕着树干转，松鼠在树干上上下奔走，鹰在树梢盘旋。镜头从岸上绕树一周，推到龙首，再沿着树干仰视树冠。",
      animated: true,
      play_length: 1440,
      default_tick: 360,
      compare_tick: 360,
      still_samples: 16,
      still_aperture: 0.5F,
      still_focus: 14.0F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 14,
      id: "rain",
      code: "15",
      title: "雨夜奥丁阻击战 / 父亲断后",
      tags: "雨夜高架 · 城市峡谷 · 实时跟随 · 迈巴赫 · 奥丁与八足马 · 长刀斩影 · 气幕慢动作 · 神枪雨 · 体积血雾 · 水壁突围 · 九镜头 CG",
      summary: "暴雨中的城市高架桥，两侧 40 栋立面高楼与桥塔切入雨幕。父亲掷出手提箱，箱体亮起冷光诱开 20 个拟人刺客；他回身断后，在气幕慢动作中踏步、挥刀、跃斩奥丁。神枪如金色流星雨落下，父亲中击坠落，血雾蒸腾；他回头命令楚子航，掷刀再挡八足马。第二发神枪击碎水壁，迈巴赫冲破水幕没入夜色。48 秒九镜头 CG 短片，全部动作、镜头与 FX 由本章 demo 使用引擎现有机制编排。",
      animated: true,
      play_length: 2880,
      default_tick: 0,
      compare_tick: 1500,
      still_samples: 32,
      still_aperture: 0.0F,
      still_focus: 6.0F,
      frame_scale: 1.25F,
      auto_quality: false,
      indirect_stride: 6,
      hidden: false,
    },
    SceneMeta::{
      index: 15,
      id: "flange",
      code: "16",
      title: "工业级法兰圈 · 精密机加工",
      tags: "对焊法兰 · 12 螺栓孔 · 车削刀纹 · 密封面 · 金属缠绕垫 · 六角螺母与螺柱 · 花岗岩平板",
      summary: "深色工业检测台上的工业级对焊法兰圈：12 个真实贯穿的螺栓孔、凸面密封面与倒角、锥形颈部的锻造过渡、车削同心刀纹的钢质贴图，旁边摆放一只较小规格的金属缠绕垫片，以及浅钢托盘里的螺柱、六角螺母与垫圈，全部由本章的程序化网格与贴图现场生成。",
      animated: true,
      play_length: 720,
      default_tick: 0,
      compare_tick: 240,
      still_samples: 24,
      still_aperture: 0.02F,
      still_focus: 5.5F,
      frame_scale: 1.0F,
      auto_quality: true,
      indirect_stride: 6,
      hidden: false,
    },
  ]
}

///|
fn find_scene(id : String) -> SceneMeta {
  let list = showcase_scenes()
  for item in list {
    if item.id == id {
      return item
    }
  }
  list[0]
}

///|
// the chapters the page lists: a hidden one opens only by its address
fn shown_scenes() -> Array[SceneMeta] {
  let shown : Array[SceneMeta] = []
  for item in showcase_scenes() {
    if !item.hidden {
      shown.push(item)
    }
  }
  shown
}

///|
// the chapter a step of the page lands on: the next or the previous one that
// is listed, so a hidden chapter is stepped over and stepped out of
fn scene_step_index(current : Int32, delta : Int32) -> Int32 {
  let list = showcase_scenes()
  let count = list.length()
  let mut next_idx = ((current + delta) % count + count) % count
  let mut steps = 0
  while list[next_idx].hidden && steps < count {
    next_idx = ((next_idx + delta) % count + count) % count
    steps += 1
  }
  next_idx
}

///|
fn scene_meta_js(meta : SceneMeta) -> JsObject {
  let obj = js_object_new()
  js_set(obj, "index", to_js(meta.index))
  js_set(obj, "id", to_js(meta.id))
  js_set(obj, "code", to_js(meta.code))
  js_set(obj, "title", to_js(meta.title))
  js_set(obj, "tags", to_js(meta.tags))
  js_set(obj, "summary", to_js(meta.summary))
  js_set(obj, "animated", to_js(meta.animated))
  js_set(obj, "playLength", to_js(meta.play_length))
  js_set(obj, "defaultTick", to_js(meta.default_tick))
  js_set(obj, "compareTick", to_js(meta.compare_tick))
  js_set(obj, "stillSamples", to_js(meta.still_samples))
  js_set(obj, "stillAperture", to_js(meta.still_aperture))
  js_set(obj, "stillFocus", to_js(meta.still_focus))
  js_set(obj, "frameScale", to_js(meta.frame_scale))
  js_set(obj, "autoQuality", to_js(meta.auto_quality))
  js_set(obj, "indirectStride", to_js(meta.indirect_stride))
  js_set(obj, "hidden", to_js(meta.hidden))
  obj
}

///|
fn s_sin(x : Float) -> Float {
  Float::from_double(@math.sin(x.to_double()))
}

///|
fn s_cos(x : Float) -> Float {
  Float::from_double(@math.cos(x.to_double()))
}

///|
fn s_atan2(y : Float, x : Float) -> Float {
  Float::from_double(@math.atan2(y.to_double(), x.to_double()))
}

///|
fn s_asin(value : Float) -> Float {
  Float::from_double(@math.asin(value.to_double()))
}

///|
fn s_clamp_byte(v : Float) -> Int32 {
  let n = (v * 255.0F).to_int()
  if n < 0 {
    0
  } else if n > 255 {
    255
  } else {
    n
  }
}

///|
fn s_pt2(x : Float, y : Float) -> JsValue {
  to_js(js_array_from([x, y]))
}

///|
fn s_pt3(x : Float, y : Float, z : Float) -> JsValue {
  to_js(js_array_from([x, y, z]))
}

///|
fn s_spawn(
  state : AppState,
  shape : String,
  pos : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  color : Int32,
  label~ : String = "",
) -> Int32 {
  let id = js_int(
    call_engine(state, "spawn", [
      to_js(spawn_config(shape, pos, scale, rot, color)),
    ]),
    "lastSpawned",
  )
  if label != "" {
    ignore(call_engine(state, "label", [to_js(id), to_js(label)]))
  }
  id
}

///|
fn s_spawn_mesh(
  state : AppState,
  mesh_id : Int32,
  pos : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  color : Int32,
  label~ : String = "",
) -> Int32 {
  let cfg = js_object_new()
  js_set(cfg, "meshId", to_js(mesh_id))
  js_set(cfg, "position", to_js(vec3_array(pos)))
  js_set(cfg, "scale", to_js(vec3_array(scale)))
  js_set(cfg, "rotation", to_js(vec3_array(rot)))
  js_set(cfg, "color", to_js(color))
  let id = js_int(call_engine(state, "spawnMesh", [to_js(cfg)]), "lastSpawned")
  if label != "" {
    ignore(call_engine(state, "label", [to_js(id), to_js(label)]))
  }
  id
}

///|
fn s_mat(
  state : AppState,
  id : Int32,
  metallic : Float,
  roughness : Float,
  emissive~ : Float = 0.0F,
  pattern~ : Int32 = 0,
  pattern_scale~ : Float = 1.0F,
  clearcoat~ : Float = 0.0F,
  scatter~ : Float = 0.0F,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "metallic", to_js(metallic))
  js_set(cfg, "roughness", to_js(roughness))
  js_set(cfg, "emissive", to_js(emissive))
  js_set(cfg, "pattern", to_js(pattern))
  js_set(cfg, "patternScale", to_js(pattern_scale))
  js_set(cfg, "clearcoat", to_js(clearcoat))
  js_set(cfg, "scatter", to_js(scatter))
  engine_do(state, "material", [to_js(id), to_js(cfg)])
}

///|
fn s_uv(
  state : AppState,
  id : Int32,
  sx : Float,
  sy : Float,
  ox : Float,
  oy : Float,
) -> Unit {
  let cfg = js_object_new()
  let sc = js_object_new()
  js_set(sc, "x", to_js(sx))
  js_set(sc, "y", to_js(sy))
  let off = js_object_new()
  js_set(off, "x", to_js(ox))
  js_set(off, "y", to_js(oy))
  js_set(cfg, "scale", to_js(sc))
  js_set(cfg, "offset", to_js(off))
  engine_do(state, "uvTransform", [to_js(id), to_js(cfg)])
}

///|
fn s_env(
  state : AppState,
  exposure~ : Float = 1.0F,
  ambient_color~ : Int32 = 0x8CA8D8,
  ambient_intensity~ : Float = 0.85F,
  ambient_model~ : String = "sky",
  sky_strength~ : Float = 0.0F,
  sky_background~ : Float = 0.0F,
  shadow_softness~ : Float = 0.65F,
  ssr_strength~ : Float = 0.0F,
  ao_strength~ : Float = 0.35F,
  ao_radius~ : Float = 0.5F,
  bloom_strength~ : Float = 0.25F,
  bloom_threshold~ : Float = 1.15F,
  lamp_shadows~ : Float = 0.0F,
  haze~ : Float = 0.0F,
  haze_distance~ : Float = 12.0F,
  star_field~ : Float = 0.0F,
  grade_saturation~ : Float = 1.0F,
  grade_contrast~ : Float = 1.0F,
  grade_vignette~ : Float = 0.0F,
  aperture~ : Float = 0.0F,
  focus~ : Float = 1.0F,
) -> Unit {
  let env = js_object_new()
  js_set(env, "exposure", to_js(exposure))
  js_set(env, "ambientColor", to_js(ambient_color))
  js_set(env, "ambientIntensity", to_js(ambient_intensity))
  js_set(env, "ambientModel", to_js(ambient_model))
  js_set(env, "skyStrength", to_js(sky_strength))
  js_set(env, "skyBackground", to_js(sky_background))
  js_set(env, "shadowSoftness", to_js(shadow_softness))
  js_set(env, "ssrStrength", to_js(ssr_strength))
  js_set(env, "aoStrength", to_js(ao_strength))
  js_set(env, "aoRadius", to_js(ao_radius))
  js_set(env, "bloomStrength", to_js(bloom_strength))
  js_set(env, "bloomThreshold", to_js(bloom_threshold))
  js_set(env, "lampShadows", to_js(lamp_shadows))
  js_set(env, "haze", to_js(haze))
  js_set(env, "hazeDistance", to_js(haze_distance))
  js_set(env, "starField", to_js(star_field))
  js_set(env, "gradeSaturation", to_js(grade_saturation))
  js_set(env, "gradeContrast", to_js(grade_contrast))
  js_set(env, "gradeVignette", to_js(grade_vignette))
  js_set(env, "aperture", to_js(aperture))
  js_set(env, "focus", to_js(focus))
  engine_do(state, "environment", [to_js(env)])
}

///|
fn s_build_box(state : AppState, w : Float, h : Float, d : Float) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("box"))
  js_set(spec, "width", to_js(w))
  js_set(spec, "height", to_js(h))
  js_set(spec, "depth", to_js(d))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn s_build_plane(state : AppState, w : Float, d : Float) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("plane"))
  js_set(spec, "width", to_js(w))
  js_set(spec, "depth", to_js(d))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn s_plane_mesh(state : AppState) -> Int32 {
  s_build_plane(state, 21.0F, 17.0F)
}

///|
fn s_sphere_mesh(state : AppState) -> Int32 {
  s_build_sphere(state, 0.32F, 28, 18)
}

///|
fn s_build_sphere(
  state : AppState,
  radius : Float,
  segments : Int32,
  rings : Int32,
) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("sphere"))
  js_set(spec, "radius", to_js(radius))
  js_set(spec, "segments", to_js(segments))
  js_set(spec, "rings", to_js(rings))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn s_build_cylinder(
  state : AppState,
  radius_top : Float,
  radius_bottom : Float,
  height : Float,
  segments : Int32,
) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("cylinder"))
  js_set(spec, "radiusTop", to_js(radius_top))
  js_set(spec, "radiusBottom", to_js(radius_bottom))
  js_set(spec, "height", to_js(height))
  js_set(spec, "segments", to_js(segments))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn s_build_torus(
  state : AppState,
  major : Float,
  minor : Float,
  segments : Int32,
  tube_segments : Int32,
) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("torus"))
  js_set(spec, "majorRadius", to_js(major))
  js_set(spec, "minorRadius", to_js(minor))
  js_set(spec, "majorSegments", to_js(segments))
  js_set(spec, "minorSegments", to_js(tube_segments))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn s_merge_part(
  mesh_id : Int32,
  pos : Vec3F,
  scale : Vec3F,
  rot~ : Vec3F = Vec3F::zero(),
) -> JsObject {
  let part = js_object_new()
  js_set(part, "meshId", to_js(mesh_id))
  js_set(part, "position", to_js(vec3_array(pos)))
  js_set(part, "scale", to_js(vec3_array(scale)))
  js_set(part, "rotation", to_js(vec3_array(rot)))
  part
}

///|
fn s_upload_rgba_cached(
  state : AppState,
  key : String,
  width : Int32,
  height : Int32,
  wrap : Int32,
  build : () -> Array[Int32],
) -> Int32 {
  let cached = js_get(to_js(state.texture_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let pixels = build()
  let cfg = js_object_new()
  js_set(cfg, "width", to_js(width))
  js_set(cfg, "height", to_js(height))
  js_set(cfg, "wrap", to_js(wrap))
  js_set(cfg, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(cfg, "pixels", to_js(js_array_from(pixels)))
  let id = js_int(call_engine(state, "uploadTexture", [to_js(cfg)]), "id")
  js_set(state.texture_cache, key, to_js(id))
  id
}

///|
// the same for a builder that fills a byte array: a large map is copied once
fn s_upload_bytes_cached(
  state : AppState,
  key : String,
  width : Int32,
  height : Int32,
  wrap : Int32,
  build : () -> JsUint8Array,
) -> Int32 {
  let cached = js_get(to_js(state.texture_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let cfg = js_object_new()
  js_set(cfg, "width", to_js(width))
  js_set(cfg, "height", to_js(height))
  js_set(cfg, "wrap", to_js(wrap))
  js_set(cfg, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(cfg, "pixels", to_js(build()))
  let id = js_int(call_engine(state, "uploadTexture", [to_js(cfg)]), "id")
  js_set(state.texture_cache, key, to_js(id))
  id
}

///|
fn s_proc_tex(
  state : AppState,
  kind : String,
  width : Int32,
  height : Int32,
  seed : Int32,
) -> Int32 {
  let cfg = js_object_new()
  js_set(cfg, "kind", to_js(kind))
  js_set(cfg, "width", to_js(width))
  js_set(cfg, "height", to_js(height))
  js_set(cfg, "seed", to_js(seed))
  js_int(call_engine(state, "uploadProceduralTexture", [to_js(cfg)]), "id")
}

///|
fn s_place_lamp(
  state : AppState,
  pos : Vec3F,
  radius : Float,
  color : Int32,
  intensity : Float,
  label : String,
) -> Int32 {
  let id = s_spawn(
    state,
    "orb",
    pos,
    Vec3F::{ x: radius, y: radius, z: radius, },
    Vec3F::zero(),
    color,
    label~,
  )
  s_mat(state, id, 0.0F, 0.2F, emissive=2.8F)
  let cfg = js_object_new()
  js_set(cfg, "target", to_js(id))
  js_set(cfg, "color", to_js(color))
  js_set(cfg, "intensity", to_js(intensity))
  engine_do(state, "lamp", [to_js(cfg)])
  id
}

///|
fn s_collider(
  state : AppState,
  target : Int32,
  kind : String,
  is_static : Bool,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "kind", to_js(kind))
  js_set(cfg, "isStatic", to_js(is_static))
  engine_do(state, "collider", [to_js(cfg)])
}

///|
fn s_track_keys(
  state : AppState,
  id : Int32,
  target : Int32,
  property : String,
  mode : String,
  interp : String,
  length : Int32,
  keys : Array[JsValue],
  relative~ : Bool = false,
  angles~ : Bool = false,
  wrap_x~ : Float = 0.0F,
  wrap_y~ : Float = 0.0F,
  wrap_z~ : Float = 0.0F,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "id", to_js(id))
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "property", to_js(property))
  js_set(cfg, "kind", to_js("keys"))
  js_set(cfg, "mode", to_js(mode))
  js_set(cfg, "interp", to_js(interp))
  js_set(cfg, "length", to_js(length))
  js_set(cfg, "keys", to_js(js_array_from(keys)))
  if relative {
    js_set(cfg, "relative", to_js(true))
  }
  if angles {
    js_set(cfg, "angles", to_js(true))
  }
  if wrap_x != 0.0F || wrap_y != 0.0F || wrap_z != 0.0F {
    let wrap : Array[JsValue] = [to_js(wrap_x), to_js(wrap_y), to_js(wrap_z)]
    js_set(cfg, "wrap", to_js(js_array_from(wrap)))
  }
  engine_do(state, "track", [to_js(cfg)])
}

///|
fn s_track_orbit(
  state : AppState,
  id : Int32,
  target : Int32,
  property : String,
  centre : Vec3F,
  rx : Float,
  rz : Float,
  period : Int32,
  phase : Int32,
  yaw : Float,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "id", to_js(id))
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "property", to_js(property))
  js_set(cfg, "kind", to_js("orbit"))
  js_set(cfg, "mode", to_js("loop"))
  js_set(cfg, "length", to_js(period))
  js_set(cfg, "centre", to_js(vec3_array(centre)))
  js_set(cfg, "radii", to_js(js_array_from([rx, rz])))
  js_set(cfg, "period", to_js(period))
  js_set(cfg, "phase", to_js(phase))
  js_set(cfg, "yaw", to_js(yaw))
  engine_do(state, "track", [to_js(cfg)])
}

///|
fn s_track_spring(
  state : AppState,
  id : Int32,
  target : Int32,
  property : String,
  length : Int32,
  from_vec : Vec3F,
  to_vec : Vec3F,
  omega : Float,
  damping : Float,
  relative~ : Bool = false,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "id", to_js(id))
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "property", to_js(property))
  js_set(cfg, "kind", to_js("spring"))
  js_set(cfg, "mode", to_js("loop"))
  js_set(cfg, "length", to_js(length))
  js_set(cfg, "from", to_js(vec3_array(from_vec)))
  js_set(cfg, "to", to_js(vec3_array(to_vec)))
  js_set(cfg, "omega", to_js(omega))
  js_set(cfg, "damping", to_js(damping))
  if relative {
    js_set(cfg, "relative", to_js(true))
  }
  engine_do(state, "track", [to_js(cfg)])
}

///|
fn s_track_noise(
  state : AppState,
  id : Int32,
  target : Int32,
  property : String,
  length : Int32,
  base : Vec3F,
  amplitude : Vec3F,
  frequency : Float,
  octaves : Int32,
  seed : Int32,
  relative~ : Bool = false,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "id", to_js(id))
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "property", to_js(property))
  js_set(cfg, "kind", to_js("noise"))
  js_set(cfg, "mode", to_js("loop"))
  js_set(cfg, "length", to_js(length))
  js_set(cfg, "base", to_js(vec3_array(base)))
  js_set(cfg, "amplitude", to_js(vec3_array(amplitude)))
  js_set(cfg, "frequency", to_js(frequency))
  js_set(cfg, "octaves", to_js(octaves))
  js_set(cfg, "seed", to_js(seed))
  if relative {
    js_set(cfg, "relative", to_js(true))
  }
  engine_do(state, "track", [to_js(cfg)])
}

///|
fn s_key4(tick : Float, x : Float, y : Float, z : Float) -> JsValue {
  to_js(js_array_from([tick, x, y, z]))
}

///|
priv struct PoolSurface {
  mesh_id : Int32
  cols : Int32
  rows : Int32
  width : Float
  depth : Float
  mut last_tick : Int32
}

///|
fn pool_height(x : Float, z : Float, phase : Float) -> Float {
  let r1 = (x * x + z * z).sqrt()
  let r2 = ((x - 0.85F) * (x - 0.85F) + (z + 0.55F) * (z + 0.55F)).sqrt()
  let r3 = ((x + 0.85F) * (x + 0.85F) + (z - 0.55F) * (z - 0.55F)).sqrt()
  let w1 = s_sin(r1 * 5.2F - phase * 2.0F) * 0.022F / (1.0F + r1 * 0.65F)
  let w2 = s_sin(r2 * 6.4F - phase * 3.0F + 1.1F) * 0.012F / (1.0F + r2 * 0.8F)
  let w3 = s_sin(r3 * 6.0F - phase * 2.0F + 2.5F) * 0.012F / (1.0F + r3 * 0.8F)
  let breeze = s_sin(x * 1.9F + z * 1.4F + phase) * 0.008F
  w1 + w2 + w3 + breeze
}

///|
fn pool_vertices(
  cols : Int32,
  rows : Int32,
  width : Float,
  depth : Float,
  tick : Int32,
) -> Array[Float] {
  let phase = Float::from_int(tick) / 300.0F * 6.2831853F * 2.0F
  let vertices : Array[Float] = []
  let eps = 0.04F
  for r in 0..<rows {
    let v = Float::from_int(r) / Float::from_int(rows - 1)
    let z = (v - 0.5F) * depth
    for c in 0..<cols {
      let u = Float::from_int(c) / Float::from_int(cols - 1)
      let x = (u - 0.5F) * width
      let h = pool_height(x, z, phase)
      let hx = (pool_height(x + eps, z, phase) - pool_height(x - eps, z, phase)) /
        (2.0F * eps)
      let hz = (pool_height(x, z + eps, phase) - pool_height(x, z - eps, phase)) /
        (2.0F * eps)
      let n = vector_normalize(Vec3F::{ x: -hx, y: 1.0F, z: -hz, })
      vertices.push(x)
      vertices.push(h)
      vertices.push(z)
      vertices.push(n.x)
      vertices.push(n.y)
      vertices.push(n.z)
      vertices.push(u)
      vertices.push(v)
    }
  }
  vertices
}

///|
fn s_upload_mesh_cached(
  state : AppState,
  key : String,
  build : () -> (Array[Float], Array[Int32]),
) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let (vertices, indices) = build()
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(js_array_from(vertices)),
      to_js(js_array_from(indices)),
    ]),
    "id",
  )
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn pool_create(
  state : AppState,
  cols : Int32,
  rows : Int32,
  width : Float,
  depth : Float,
) -> PoolSurface {
  let cached = js_get(to_js(state.mesh_cache), "atrium-pool")
  let mesh_id = if !(js_is_undefined(cached) || js_is_null(cached)) {
    from_js(cached)
  } else {
    let vertices = pool_vertices(cols, rows, width, depth, 0)
    let indices : Array[Int32] = []
    for r in 0..<(rows - 1) {
      for c in 0..<(cols - 1) {
        let a = r * cols + c
        let b = a + 1
        let d = a + cols
        let e = d + 1
        indices.push(a)
        indices.push(d)
        indices.push(b)
        indices.push(b)
        indices.push(d)
        indices.push(e)
      }
    }
    let id = js_int(
      call_engine(state, "uploadMesh", [
        to_js(js_array_from(vertices)),
        to_js(js_array_from(indices)),
      ]),
      "id",
    )
    js_set(state.mesh_cache, "atrium-pool", to_js(id))
    id
  }
  PoolSurface::{ mesh_id, cols, rows, width, depth, last_tick: -1, }
}

///|
fn pool_update(state : AppState, pool : PoolSurface, tick : Int32) -> Unit {
  if pool.last_tick == tick {
    return
  }
  let vertices = pool_vertices(
    pool.cols,
    pool.rows,
    pool.width,
    pool.depth,
    tick,
  )
  engine_do(state, "updateMesh", [
    to_js(pool.mesh_id),
    to_js(js_array_from(vertices)),
  ])
  pool.last_tick = tick
}

///|
// an angle brought back into [-pi, pi)
fn s_wrap_angle(value : Float) -> Float {
  let turn = value + 3.1415927F
  turn -
  Float::from_int((turn / 6.2831853F).floor().to_int()) * 6.2831853F -
  3.1415927F
}

///|
// a gull on a wheeling orbit: a body with two flat wings that flap about it.
// `rx` and `rz` are the orbit's radii round `centre`, `phase` an angle, and
// the gull takes five tracks from `track_base`. The heading is kept unwrapped
// from key to key so linear interpolation never spins the body the long way
// round.
fn s_gull(
  state : AppState,
  index : Int32,
  centre : Vec3F,
  rx : Float,
  rz : Float,
  period : Int32,
  phase : Float,
  track_base : Int32,
) -> Unit {
  let still = Vec3F::zero()
  let body = s_spawn(
    state,
    "orb",
    centre,
    s_v(0.15F, 0.034F, 0.030F),
    still,
    0xF2F2EE,
    label="gull-\{index}",
  )
  let left = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.0F, -0.13F),
    s_v(0.085F, 0.006F, 0.125F),
    still,
    0xC9CED4,
    label="gull-\{index}-wing-l",
  )
  let right = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.0F, 0.13F),
    s_v(0.085F, 0.006F, 0.125F),
    still,
    0xC9CED4,
    label="gull-\{index}-wing-r",
  )
  engine_do(state, "parent", [to_js(left), to_js(body)])
  engine_do(state, "parent", [to_js(right), to_js(body)])
  let step = period / 36
  let place : Array[JsValue] = []
  let heading : Array[JsValue] = []
  let mut yaw = 0.0F
  for k in 0..<=36 {
    let omega = 6.2831853F * Float::from_int(k) / 36.0F + phase
    place.push(
      s_key4(
        Float::from_int(k * step),
        centre.x + rx * s_cos(omega),
        centre.y,
        centre.z + rz * s_sin(omega),
      ),
    )
    // the body's +x axis follows the direction of flight
    let raw = s_atan2(-rz * s_cos(omega), -rx * s_sin(omega))
    yaw = if k == 0 { raw } else { yaw + s_wrap_angle(raw - yaw) }
    heading.push(s_key4(Float::from_int(k * step), 0.0F, yaw, 0.0F))
  }
  s_track_keys(
    state, track_base, body, "position", "loop", "linear", period, place,
  )
  s_track_keys(
    state,
    track_base + 1,
    body,
    "rotation",
    "loop",
    "linear",
    period,
    heading,
  )
  s_track_noise(
    state,
    track_base + 4,
    body,
    "position",
    period,
    Vec3F::zero(),
    s_v(0.0F, 0.22F, 0.0F),
    3.0F,
    2,
    90 + index,
    relative=true,
  )
  for (wing, sign, offset) in [(left, 1.0F, 2), (right, -1.0F, 3)] {
    let keys : Array[JsValue] = []
    for k in 0..<=6 {
      let lift = 0.55F * s_sin(6.2831853F * Float::from_int(k) / 6.0F + phase)
      keys.push(s_key4(Float::from_int(k * 4), sign * lift, 0.0F, 0.0F))
    }
    s_track_keys(
      state,
      track_base + offset,
      wing,
      "rotation",
      "loop",
      "smooth",
      24,
      keys,
    )
  }
}
