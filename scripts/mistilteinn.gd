extends Node2D

enum FishState { FISH_IDLE, FISH_WAITING, FISH_BITE }

var CATCH_POOL: PackedStringArray = PackedStringArray([
	"Cá Bạch Ngân",
	"Cá Chép Vườn Kính",
	"Cá Tép Xanh",
	"Ốc Vỏ Rêu",
	"Bu-lông Hangar Cũ",
])

# Per-frame crop rects & boot-aligned offsets for zero_two_4dir.png (3858x960, non-uniform spacing).
# Order: 0 = Front, 1 = Left, 2 = Right, 3 = Back.
var ZERO_TWO_REGIONS: Array[Rect2] = [
	Rect2(300, 203, 394, 608),
	Rect2(1286, 220, 380, 606),
	Rect2(2198, 220, 379, 606),
	Rect2(3155, 220, 424, 590),
]

var ZERO_TWO_OFFSETS: Array[Vector2] = [
	Vector2(-197, -606),
	Vector2(-160, -604),
	Vector2(-219, -604),
	Vector2(-211, -588),
]

# Per-frame crop rects & shoe-aligned offsets for hiro_4dir.png (4096x1024).
# Order: 0 = Front, 1 = 3/4 Left, 2 = 3/4 Right, 3 = Back.
var HIRO_REGIONS: Array[Rect2] = [
	Rect2(270, 51, 483, 944),
	Rect2(1296, 51, 486, 944),
	Rect2(2314, 51, 486, 944),
	Rect2(3342, 51, 483, 944),
]

var HIRO_OFFSETS: Array[Vector2] = [
	Vector2(-242, -939),
	Vector2(-242, -939),
	Vector2(-243, -939),
	Vector2(-241, -939),
]

var ZEROTWO_STAGE0_LINES: Array[String] = [
	"Lồng chim hôm nay im ắng lạ thường... sắp xuất kích mà chẳng ai báo trước lời nào, Darling.",
	"Họ không gửi bản tóm tắt đâu. Bước ra khỏi vòm kính kia là phải tự xoay xở đấy.",
	"Mặt hồ vẫn lặng thế này, nhưng dưới Hangar chắc đang mở khóa cổng rồi.",
]

var ZEROTWO_STAGE1_LINES: Array[String] = [
	"Con Moho đó dữ phết... nhưng thứ làm tôi gai người là mệnh lệnh lạnh tanh từ phòng chỉ huy.",
	"Họ đẩy chúng ta đi tiếp mà chẳng buồn giải thích thêm chữ nào. Cẩn thận đấy, Darling.",
	"Nghỉ lấy sức chút đi. Cảm giác lần xuất kích tới sẽ không đơn giản như dọn bãi đâu.",
]

var ZEROTWO_STAGE2_LINES: Array[String] = [
	"Đám mẫu Nine chỉ ra tay khi bên trên muốn bưng bít thứ gì đó thôi, Darling.",
	"Chạm trán một Franxx khác ở ngoài kia... càng lúc tôi càng chẳng tin nổi lời APE.",
	"Dù người lớn có giấu giếm điều gì sau bức tường kính này, cứ đi cùng tôi là được.",
]

var ZEROTWO_STAGE3_LINES: Array[String] = [
	"Ánh mắt 001 dưới Gran Crevasse... đó không phải quái vật vô tri, Darling.",
	"Kể cả khi cả thế giới ngoài kia sụp đổ, tôi chỉ cần ở cạnh cậu thôi.",
	"Máu xanh trong vực thẳm đó vẫn làm tôi rùng mình... đừng rời xa tôi nhé.",
]

var NPC_CATCH_LINES: Array[String] = [
	"Ồ, kéo lên gọn đấy!",
	"Con này nhìn ngon mắt phết.",
	"Hay lắm, câu thêm con nữa đi.",
]

const NPC_JUNK_LINE: String = "Hả? Đồ dưới Hangar rơi lên tận đây à?"
const NPC_EARLY_LINE: String = "Nóng vội quá rồi đấy."
const NPC_MISS_LINE: String = "Chậm mất một nhịp rồi, tiếc ghê."

var GORO_STAGE0_LINES: Array[String] = [
	"Lạ thật... có lệnh chuẩn bị xuống Hangar mà bên trên không gửi thông tin nhiệm vụ nào.",
	"Ra ngoài vòm kính mà không biết trước gì lúc nào cũng thấy ngột ngạt. Cậu chuẩn bị kỹ nhé.",
	"Cả sân viện yên tĩnh quá mức, cứ như Đội 13 phải tự đoán xem ngoài kia có gì.",
]

var GORO_STAGE1_LINES: Array[String] = [
	"Sống sót sau trận đụng độ Moho là mừng lắm rồi... tay tôi nãy giờ vẫn còn hơi run.",
	"Cậu có để ý không? Lệnh điều động gần đây khô khốc và lạnh lùng hơn trước nhiều.",
	"Họ chẳng hỏi thăm tình trạng phi công lấy một câu, chỉ báo giữ nguyên trạng thái chờ lệnh.",
]

var GORO_STAGE2_LINES: Array[String] = [
	"Đến giờ tôi vẫn chưa hết bàng hoàng... sao một Franxx dòng Nine lại cản đường chúng ta?",
	"Nơi đó giống chỗ con người từng sống hơn là bãi chiến trường. APE đang giấu chúng ta chuyện gì vậy?",
	"Không ai trong nhà dám nói to, nhưng ai cũng bắt đầu nghi ngờ những mệnh lệnh từ trên rồi.",
]

var GORO_STAGE3_LINES: Array[String] = [
	"Công chúa Klaxosaur biết suy nghĩ như chúng ta... vậy bấy lâu nay ta đang đánh ai?",
	"Dù ngoài Gran Crevasse có đáng sợ thế nào, miễn cả Đội 13 còn bên nhau là đủ.",
	"Không khí trong sân yên quá... tôi chỉ mong mọi người mãi an toàn ở Mistilteinn.",
]

var ICHIGO_STAGE0_LINES: Array[String] = [
	"Thang máy Hangar mở sẵn rồi, nhưng phòng chỉ huy không gửi một dòng chỉ thị nào cả.",
	"Chưa rõ bên ngoài Birdcage đang có gì đâu... lúc triển khai nhớ giữ liên lạc sát với đội.",
	"Không có họp chiến thuật, chỉ có đèn chờ ở cổng xuất kích. Tôi thấy hơi bất an.",
]

var ICHIGO_STAGE1_LINES: Array[String] = [
	"Thấy Strelizia quay về sau trận Moho là tôi thở phào rồi... lúc rung chấn dội về tôi lo lắm.",
	"Tôi vừa gửi báo cáo thương tổn, nhưng đầu dây bên kia chỉ trả lại một mã xác nhận lạnh ngắt.",
	"Mệnh lệnh dạo này xa cách một cách kỳ lạ... cứ như họ đang giấu nhẹm mục tiêu thật sự.",
]

var ICHIGO_STAGE2_LINES: Array[String] = [
	"Đấu với chính mẫu Nine của họ... mọi quy tắc tôi từng tin về APE tự dưng lung lay hết cả.",
	"Toàn bộ dữ liệu trận đụng độ vừa truyền về đã bị khóa quyền truy cập ngay lập tức.",
	"Họ đang che giấu quá nhiều thứ ngoài Birdcage. Từ giờ tôi chỉ tin vào chính Đội 13 thôi.",
]

var ICHIGO_STAGE3_LINES: Array[String] = [
	"Klaxosaur không phải quái thú vô hồn... sự thật ngoài kia lớn hơn chúng ta tưởng.",
	"Tôi không còn hiểu lệnh của APE nữa. Thứ duy nhất tôi giữ chặt là Đội 13.",
	"Cảm ơn vì đã trở về từ vực thẳm đó. Ở Mistilteinn, ít nhất ta vẫn còn nhau.",
]

const ZEROTWO_DEBRIEF_STAGE1: String = "Thoát khỏi ổ Moho đó rồi, Darling... mà giọng điều phối hôm nay lạnh lẽo lạ thật."
const ZEROTWO_DEBRIEF_STAGE2: String = "Đụng độ cả mẫu Nine ở ngoài đó... APE rốt cuộc đang che giấu chuyện gì vậy, Darling?"
const ZEROTWO_DEBRIEF_STAGE3: String = "001 nhìn thẳng vào chúng ta như con người... ngoài kia còn bí mật gì nữa, Darling?"
const ZEROTWO_SORTIE_STAGE1: String = "Về nguyên vẹn là giỏi lắm, Darling. Mệnh lệnh từ trên gửi xuống nghe chẳng chút cảm xúc nào."
const ZEROTWO_SORTIE_STAGE2: String = "Lại chạm trán bọn Nine... tôi ghét cái ánh mắt từ trên nhìn xuống của chúng, Darling."
const ZEROTWO_SORTIE_STAGE3: String = "Mừng về nhà, Darling. Sau trận với 001, tôi chỉ muốn ở yên đây với cậu thôi."
const GORO_SORTIE_STAGE1: String = "May quá, cậu về rồi! Lúc con Moho trồi lên từ lòng đất, tim tôi như muốn ngừng đập."
const GORO_SORTIE_STAGE2: String = "Cậu về được là may quá rồi... không ngờ ngoài kia lại phải đối đầu với một Franxx dòng Nine."
const GORO_SORTIE_STAGE3: String = "Về được từ Gran Crevasse là kỳ tích rồi... hóa ra bọn chúng không hề vô tri."
const ICHIGO_SORTIE_STAGE1: String = "Ơn trời cậu không sao... sau đợt chạm trán Moho vừa rồi, bên trên chỉ ghi nhận cộc lốc rồi ngắt kênh."
const ICHIGO_SORTIE_STAGE2: String = "Một mẫu Nine xuất hiện ngay giữa phế tích... APE chưa từng nói một lời nào về chuyện này."
const ICHIGO_SORTIE_STAGE3: String = "Chạm trán 001 mà vẫn trở về... từ giờ cả Đội 13 phải bảo vệ lẫn nhau chặt hơn nữa."

var ZEROTWO_POST_ENDING_DAY: Array[String] = [
	"Vòm kính vỡ rồi, gió thật ngoài kia mát quá... đi cùng tôi nhé, Darling.",
	"Hoa anh đào bay vào tận sân nhà rồi. Thế này còn giống Mistilteinn hơn cả trước kia.",
	"Dù trên kia có sụp đổ hết, tôi vẫn muốn nhìn bầu trời thật này cạnh cậu.",
]

var GORO_POST_ENDING_DAY: Array[String] = [
	"Ánh sáng xuyên thẳng qua vết nứt vòm kính... lần đầu thấy trời thật gần đến thế.",
	"Bỏ hết những lời dối trá của APE đi, ít nhất cả Đội 13 vẫn còn sống sót ở đây.",
	"Tối nay nhớ ra đốt lửa nướng cá cùng mọi người nhé, đừng đi đâu xa.",
]

var ICHIGO_POST_ENDING_DAY: Array[String] = [
	"Vòm kính không còn che chắn nữa, nhưng tôi thấy nhẹ lòng hơn bao giờ hết.",
	"Ngoài kia khắc nghiệt lắm... nhưng hễ nhìn thấy cả đội dưới mái nhà này là tôi yên tâm.",
	"Chúng ta sẽ tự chọn con đường tiếp theo, không còn nghe lệnh mù quáng nữa.",
]

var ZEROTWO_NIGHT_STAGE0: Array[String] = [
	"Lửa ấm ghê, Darling... ngoài vòm kính lạnh lẽo kia chắc chẳng ai ngồi sưởi thế này đâu.",
	"Đừng lo chuyện xuất kích ngày mai vội. Đêm nay chỉ cần nghe tiếng củi nổ thôi.",
]

var ZEROTWO_NIGHT_STAGE1: Array[String] = [
	"Sau ổ Moho ngoài kia, ngồi cạnh lửa với cậu tự dưng thấy như đang ở thế giới khác.",
	"Mệnh lệnh từ trên lạnh tanh, còn hơi lửa ở đây thì ấm thật đấy, Darling.",
]

var ZEROTWO_NIGHT_STAGE2: Array[String] = [
	"Ánh mắt lũ Nine khiến tôi buồn nôn... nướng thêm con cá ăn cho đỡ tức đi, Darling.",
	"Vòm kính nứt rồi, gió đêm luồn vào lạnh hơn nhưng tôi lại thích thế này hơn.",
]

var ZEROTWO_NIGHT_STAGE3: Array[String] = [
	"Trời thật đêm nay lấp lánh quá... 001 cũng đang nhìn lên cùng bầu trời này sao?",
	"Hôm nay cậu câu được gì thì nướng lên đi. Có Darling ở cạnh lửa là ấm nhất rồi.",
]

var GORO_NIGHT_STAGE0: Array[String] = [
	"Củi cháy đều rồi đấy. Có cá câu được thì mang lại đây nướng ăn cho ấm bụng nhé.",
	"Tối ở Mistilteinn yên bình thật, chỉ mong ngày mai ra ngoài không có chuyện gì.",
]

var GORO_NIGHT_STAGE1: Array[String] = [
	"Nãy giờ ngồi nhìn lửa mới hết run tay sau trận Moho... may mà cậu về an toàn.",
	"Mùi cá nướng làm quên bớt cái không khí lạnh ngắt trong phòng chỉ huy lúc chiều.",
]

var GORO_NIGHT_STAGE2: Array[String] = [
	"Cả đội ngồi sát lại gần lửa thế này thấy vững tâm hẳn... APE giấu chúng ta quá nhiều.",
	"Nướng miếng cá chia nhau ăn nhé, có chuyện gì khó thì ngày mai cả đội cùng tính.",
]

var GORO_NIGHT_STAGE3: Array[String] = [
	"Gió lùa qua vòm kính vỡ nghe lạ ghê... nhưng ánh lửa này vẫn giữ ấm cho cả nhà.",
	"Hóa ra Klaxosaur cũng biết đau... may mà chúng ta vẫn còn nơi để trở về sưởi ấm.",
]

var ICHIGO_NIGHT_STAGE0: Array[String] = [
	"Đừng thức khuya quá nhé... ngày mai cổng Hangar vẫn chờ lệnh đột xuất đấy.",
	"Ngồi gần lửa một lát đi, gió ngoài sân về đêm bắt đầu se lạnh rồi.",
]

var ICHIGO_NIGHT_STAGE1: Array[String] = [
	"Về đến nhà, thấy ánh lửa này rồi tôi mới tin cậu thực sự thoát khỏi trận Moho.",
	"Bên ngoài càng lạnh lùng bao nhiêu, tôi càng muốn giữ gìn từng buổi tối thế này bấy nhiêu.",
]

var ICHIGO_NIGHT_STAGE2: Array[String] = [
	"Tôi không tin báo cáo của APE nữa... nhưng tôi tin từng người ngồi quanh đống lửa này.",
	"Nhớ ăn chút cá nướng cho lại sức nhé, đợt chạm trán dòng Nine vừa rồi vất vả quá.",
]

var ICHIGO_NIGHT_STAGE3: Array[String] = [
	"Bầu trời thật trên vết vỡ vòm kính rộng lớn quá... nhưng tôi vẫn muốn giữ chặt Đội 13 ở đây.",
	"Đêm nay đừng nghĩ đến chiến đấu nữa. Nghỉ ngơi bên bếp lửa một chút đi.",
]

var MOTE_ANCHORS: Array[Vector2] = [
	Vector2(356, 260),
	Vector2(420, 310),
	Vector2(512, 290),
	Vector2(620, 340),
	Vector2(704, 300),
	Vector2(468, 430),
	Vector2(296, 336),
	Vector2(640, 448),
]

# Layered 48x64 deciduous tree anchors (16x16 trunk base), framing the 960x640 clearing.
var TREE_POSITIONS: Array[Vector2] = [
	# North woods behind Boarding House & Greenhouse.
	Vector2(64, 72), Vector2(128, 68), Vector2(172, 80),
	Vector2(288, 72), Vector2(336, 80), Vector2(384, 68),
	Vector2(448, 64), Vector2(512, 64), Vector2(576, 68),
	Vector2(636, 84), Vector2(692, 92), Vector2(748, 84),
	Vector2(804, 88), Vector2(864, 92), Vector2(900, 128),
	# East treeline behind Greenhouse.
	Vector2(664, 152), Vector2(728, 160), Vector2(792, 168), Vector2(856, 176),
	Vector2(884, 240), Vector2(888, 312), Vector2(884, 384),
	Vector2(876, 456), Vector2(860, 528),
	# West treeline framing Terminal & Lake.
	Vector2(68, 136), Vector2(68, 256), Vector2(72, 328),
	Vector2(72, 400), Vector2(76, 472), Vector2(84, 544),
	# South perimeter forest edge.
	Vector2(148, 592), Vector2(224, 596), Vector2(304, 596),
	Vector2(392, 588), Vector2(464, 596), Vector2(544, 592),
	Vector2(624, 588), Vector2(704, 592), Vector2(784, 584),
	# Accent clearing framing trees (clear of 32px dirt paths & NPCs).
	Vector2(664, 248), Vector2(640, 444), Vector2(736, 464), Vector2(456, 496),
]

const WORLD_W: float = 960.0
const WORLD_H: float = 640.0
const DEFAULT_SPAWN: Vector2 = Vector2(480, 286)
const HANGAR_SPAWN: Vector2 = Vector2(228, 178)
const PIER_FISH_SPOT: Vector2 = Vector2(336, 410)
const ACTIVE_BOBBER_POS: Vector2 = Vector2(280, 434)
const CAMPFIRE_POS: Vector2 = Vector2(544, 412)
const ZT_DAY_POS: Vector2 = Vector2(384, 368)
const GORO_DAY_POS: Vector2 = Vector2(544, 252)
const ICHIGO_DAY_POS: Vector2 = Vector2(316, 204)
const ZT_NIGHT_POS: Vector2 = Vector2(502, 410)
const GORO_NIGHT_POS: Vector2 = Vector2(586, 410)
const ICHIGO_NIGHT_POS: Vector2 = Vector2(544, 370)

# Atmosphere modulation keyframes.
const ATMO_MORNING: Color = Color(1.0, 1.0, 1.0, 1.0)
const ATMO_SUNSET: Color = Color(0.96, 0.72, 0.56, 1.0)
const ATMO_DUSK: Color = Color(0.54, 0.52, 0.76, 1.0)
const ATMO_DAWN: Color = Color(0.92, 0.80, 0.84, 1.0)
const ATMO_RECALL_COOL: Color = Color(0.76, 0.87, 0.98, 1.0)

# Canon Mistilteinn flat-pixel palette.
const GRASS_DAY: Color = Color("#63AA52")
const GRASS_SUN_DAY: Color = Color("#71B55C")
const GRASS_SHADE_DAY: Color = Color("#4D8743")
const GRASS_SAKURA: Color = Color("#88C973")
const GRASS_SUN_SAKURA: Color = Color("#96D482")
const GRASS_SHADE_SAKURA: Color = Color("#6DA85C")

const PATH_DAY: Color = Color("#C49A6C")
const PATH_EDGE_DAY: Color = Color("#A88055")
const PATH_SAKURA: Color = Color("#D4AE9C")
const PATH_EDGE_SAKURA: Color = Color("#B88F7E")

const TREE_LIGHT_DAY: Color = Color("#7BC462")
const TREE_DARK_DAY: Color = Color("#3D7A47")
const TREE_LIGHT_SUNSET: Color = Color("#C97B4B")
const TREE_DARK_SUNSET: Color = Color("#463254")
const TREE_LIGHT_SAKURA: Color = Color("#FFB7CE")
const TREE_DARK_SAKURA: Color = Color("#C97398")
const TRUNK_MAIN: Color = Color("#6B4E36")
const TRUNK_DARK: Color = Color("#4B3523")

const LAKE_MAIN_DAY: Color = Color("#4FA6C9")
const LAKE_RIM_DAY: Color = Color("#76C2DF")
const LAKE_DEEP_DAY: Color = Color("#3B87A8")
const LAKE_MAIN_SUNSET: Color = Color("#A65E6E")
const LAKE_RIM_SUNSET: Color = Color("#C9838A")
const LAKE_DEEP_SUNSET: Color = Color("#7B4256")
const LAKE_MAIN_SAKURA: Color = Color("#6BB8D6")
const LAKE_RIM_SAKURA: Color = Color("#98D2E8")
const LAKE_DEEP_SAKURA: Color = Color("#5096B5")
const LAKE_BANK: Color = Color("#4A5E56")
const PIER_WOOD: Color = Color("#825E3F")
const PIER_DARK: Color = Color("#573D27")

const HOUSE_WHITE: Color = Color("#EFECE6")
const HOUSE_SIDING: Color = Color("#DBD5CA")
const HOUSE_BASE: Color = Color("#8C7A68")
const HOUSE_BASE_DARK: Color = Color("#6F5F50")
const ROOF_RED: Color = Color("#B35C52")
const ROOF_RED_DARK: Color = Color("#8F433B")
const ROOF_RED_HI: Color = Color("#C97065")
const VINE_DARK: Color = Color("#3D7A47")
const VINE_LIGHT: Color = Color("#5C8A47")
const WINDOW_DAY: Color = Color("#88BDCB")
const WINDOW_GLOW: Color = Color("#FFE169")
const WINDOW_GLOW_HI: Color = Color("#FFF4B8")

const GLASS_MINT: Color = Color("#8CE0D0")
const GLASS_MINT_HI: Color = Color("#B8F2E7")
const GLASS_MULLION: Color = Color("#4F6B64")
const TANK_GREY: Color = Color("#9AA4AE")
const TANK_DARK: Color = Color("#6C7680")
const BRIDGE_WHITE: Color = Color("#EFECE6")
const BRIDGE_SHADE: Color = Color("#D2CCC1")
const BRIDGE_ARCH: Color = Color("#938C82")

@export var pilot_speed: float = 110.0
@export var pilot_accel: float = 950.0
@export var day_cycle_seconds: float = 180.0

@onready var water_fx: Node2D = $WaterFX
@onready var atmosphere_modulate: CanvasModulate = $AtmosphereModulate
@onready var atmosphere_fx: Node2D = $AtmosphereFX
@onready var motes_fx: Node2D = $MotesFX
@onready var dome_rim_fx: Node2D = $DomeRimFX
@onready var dome_lattice_fx: Node2D = $DomeLatticeFX
@onready var dome_cracks_fx: Node2D = $DomeCracksFX
@onready var dome_sakura_particles: CPUParticles2D = $DomeSakuraParticles
@onready var fishing_fx: Node2D = $FishingFX
@onready var bite_alert: Label = $FishingFX/BiteAlert
@onready var elevator_area: Area2D = $ElevatorArea
@onready var fishing_trigger: Area2D = $FishingTrigger
@onready var fishing_prompt: Label = $FishingTrigger/PromptLabel
@onready var npc_talk_trigger: Area2D = $NpcTalkTrigger
@onready var npc_prompt: Label = $NpcTalkTrigger/PromptLabel
@onready var goro_talk_trigger: Area2D = $GoroTalkTrigger
@onready var goro_prompt: Label = $GoroTalkTrigger/PromptLabel
@onready var ichigo_talk_trigger: Area2D = $IchigoTalkTrigger
@onready var ichigo_prompt: Label = $IchigoTalkTrigger/PromptLabel
@onready var campfire_trigger: Area2D = $CampfireTrigger
@onready var campfire_prompt: Label = $CampfireTrigger/PromptLabel
@onready var entities: Node2D = $Entities
@onready var house_canvas: Node2D = $Entities/BoardingHouse/HouseCanvas
@onready var portico_canvas: Node2D = $Entities/BoardingPortico/PorticoCanvas
@onready var greenhouse_canvas: Node2D = $Entities/Greenhouse/GreenhouseCanvas
@onready var terminal_canvas: Node2D = $Entities/ElevatorShaft/TerminalCanvas
@onready var zero_two_npc: StaticBody2D = $Entities/ZeroTwoNPC
@onready var zero_two_visual: Node2D = $Entities/ZeroTwoNPC/Visual
@onready var zero_two_sprite: Sprite2D = $Entities/ZeroTwoNPC/Visual/Sprite2D
@onready var goro_npc: StaticBody2D = $Entities/GoroNPC
@onready var goro_visual: Node2D = $Entities/GoroNPC/Visual
@onready var ichigo_npc: StaticBody2D = $Entities/IchigoNPC
@onready var ichigo_visual: Node2D = $Entities/IchigoNPC/Visual
@onready var campfire_canvas: Node2D = $Entities/CampfireSpot/CampfireCanvas
@onready var campfire_light: PointLight2D = $Entities/CampfireSpot/CampfireLight
@onready var campfire_embers: CPUParticles2D = $Entities/CampfireSpot/CampfireEmbers
@onready var roast_sfx: AudioStreamPlayer = $Entities/CampfireSpot/RoastSfx
@onready var elevator_led: Polygon2D = $Entities/ElevatorShaft/IndicatorLed
@onready var elevator_prompt: Label = $Entities/ElevatorShaft/PromptLabel
@onready var pilot: CharacterBody2D = $Entities/PilotPlayer
@onready var pilot_visual: Node2D = $Entities/PilotPlayer/Visual
@onready var pilot_sprite: Sprite2D = $Entities/PilotPlayer/Visual/Sprite2D
@onready var pilot_camera: Camera2D = $Entities/PilotPlayer/Camera2D
@onready var ui_layer: CanvasLayer = $UI
@onready var sakura_petals_fx: Control = $UI/SakuraPetalsFX
@onready var title_box: Control = $UI/TitleBox
@onready var title_label: Label = $UI/TitleBox/TitleLabel
@onready var hint_label: Label = $UI/TitleBox/HintLabel
@onready var catch_count_label: Label = $UI/CatchCountLabel
@onready var toast_label: Label = $UI/ToastLabel
@onready var npc_bubble: PanelContainer = $UI/NpcBubble
@onready var npc_bubble_label: Label = $UI/NpcBubble/Text
@onready var fade_rect: ColorRect = $UI/FadeRect
@onready var fishing_minigame: CanvasLayer = $FishingMinigame
@onready var study_timer: CanvasLayer = $StudyTimer

var _anim_time: float = 0.0
var _fx_accum: float = 0.0
var _fx_step: int = 0
var _walk_time: float = 0.0
var _in_elevator: bool = false
var _in_fishing_zone: bool = false
var _in_npc_zone: bool = false
var _in_goro_zone: bool = false
var _in_ichigo_zone: bool = false
var _in_campfire_zone: bool = false
var _campfire_lit: bool = false
var _campfire_accum: float = 0.0
var _campfire_frame: int = 0
var _roast_skewer_timer: float = 0.0
var _toast_tween: Tween
var _last_dome_stage: int = -1
var _npc_line_idx: int = 0
var _goro_line_idx: int = 0
var _ichigo_line_idx: int = 0
var _zt_welcome_pending: bool = false
var _goro_welcome_pending: bool = false
var _ichigo_welcome_pending: bool = false
var _zero_two_dir: int = -1
var _pilot_dir: int = -1
var _bubble_tween: Tween
var _bubble_world_anchor: Vector2 = Vector2.ZERO
var _title_dismissed: bool = false
var _transitioning: bool = false

var day_progress: float = 0.12
var _sakura_mode: bool = false
var _window_glow: float = 0.0
var _sunset_shimmer: float = 0.0
var _dusk_glint: float = 0.0
var _mote_alpha: float = 0.0
var _mote_accum: float = 0.0
var _petal_accum: float = 0.0
var _last_visual_glow: float = -1.0
var _last_visual_sunset: float = -1.0
var _last_visual_dusk: float = -1.0
var _last_visual_sakura: bool = false
var _overgrown_mode: bool = false
var _manual_overgrown_toggle: bool = false
var _last_visual_overgrown: bool = false
var _recall_cool_tint: float = 0.0
var _cam_led_on: bool = true

const ATMO_OVERGROWN: Color = Color(0.80, 0.85, 0.83, 1.0)
const GRASS_OVERGROWN: Color = Color("#5C8A47")
const GRASS_SUN_OVERGROWN: Color = Color("#699654")
const GRASS_SHADE_OVERGROWN: Color = Color("#2B4736")
const PATH_OVERGROWN: Color = Color("#8C7A68")
const PATH_EDGE_OVERGROWN: Color = Color("#6E5F51")
const TREE_LIGHT_OVERGROWN: Color = Color("#5C8A47")
const TREE_DARK_OVERGROWN: Color = Color("#2B4736")
const LAKE_MAIN_OVERGROWN: Color = Color("#48737A")
const LAKE_RIM_OVERGROWN: Color = Color("#5F8B91")
const LAKE_DEEP_OVERGROWN: Color = Color("#34555C")
const WINDOW_UNLIT: Color = Color("#263038")

var ZEROTWO_OVERGROWN_LINES: Array[String] = [
	"Điện tắt hết rồi... nhưng ở đây với cậu thế này cũng không tệ, Darling.",
	"Cỏ mọc cao quá rồi nhỉ. Giống như cả thế giới chỉ còn mỗi chúng ta.",
	"Đừng lo, dù không còn ai tiếp tế, tôi vẫn sẽ đi cùng cậu.",
]

var GORO_OVERGROWN_LINES: Array[String] = [
	"Plantation 13 sập rồi, nhưng Mistilteinn vẫn còn nguyên vẹn... may thật.",
	"Cả đội phải tự lo đồ ăn rồi đây. Hôm nay cậu câu thêm ít cá nhé?",
	"Không có người lớn ra lệnh nữa, tự dưng thấy hơi lạ nhưng cũng nhẹ nhõm.",
]

var ICHIGO_OVERGROWN_LINES: Array[String] = [
	"Hệ thống điện ngừng rồi, nhưng thang máy xuống Hangar vẫn còn pin dự phòng.",
	"Vườn kính héo bớt rồi... lát nữa tôi với mọi người sẽ ra dọn lại.",
	"Dù chuyện gì xảy ra, cả Đội 13 vẫn ở bên nhau.",
]
var _tree_canopies: Array[Node2D] = []

var _fish_state: FishState = FishState.FISH_IDLE
var _fishing_open: bool = false
var _debrief_open: bool = false
var _fish_settling: bool = false
var _bite_elapsed: float = 0.0
var _catch_count: int = 0
var _count_tween: Tween

var ENDING_LINES: Array[String] = [
	"Bầu trời dưới vòm kính Mistilteinn vẫn dịu dàng như chưa từng có vực thẳm nào ngoài kia.",
	"Nhưng ánh mắt của 001 dưới Gran Crevasse... không phải ánh mắt của một quái vật vô tri.",
	"Kẻ ra lệnh trên cao đã giấu cả sự thật về Klaxosaur, lẫn lý do chúng ta tồn tại.",
	"Trước khi cơn bão mới ập tới, thứ duy nhất ta có thể giữ chặt là Đội 13 — ngay dưới mái nhà này.",
]
var _ending_open: bool = false
var _ending_closing: bool = false
var _ending_lock: bool = false
var _ending_step: int = 0
var _ending_layer: CanvasLayer = null
var _ending_root: Control = null
var _ending_line_label: Label = null
var _ending_hint_label: Label = null
var _ending_final_label: Label = null
var _ending_tween: Tween = null

var _title_menu_open: bool = false
var _title_menu_closing: bool = false
var _title_confirm_new: bool = false
var _title_selected: int = 0
var _title_options: Array[String] = []
var _title_option_rows: Array[Control] = []
var _title_option_labels: Array[Label] = []
var _title_overlay_layer: CanvasLayer = null
var _title_overlay_root: Control = null
var _title_backdrop: Control = null
var _title_overlay_tween: Tween = null


func _ready() -> void:
	Engine.time_scale = 1.0
	day_progress = GameState.day_progress
	_sakura_mode = GameState.sakura_mode
	_overgrown_mode = GameState.overgrown_mode
	_catch_count = maxi(GameState.fish_caught, GameState.catch_count)
	GameState.fish_caught = _catch_count
	_zt_welcome_pending = GameState.post_sortie_pending
	_goro_welcome_pending = GameState.post_sortie_pending
	_ichigo_welcome_pending = GameState.post_sortie_pending

	var sortie_outcome: String = GameState.last_sortie_outcome
	var arrival: String = GameState.arrival_mode
	var show_live_title: bool = (not GameState.session_active) and (not GameState.title_dismissed) and (sortie_outcome == "")
	var show_moho_debrief: bool = GameState.moho_debrief_pending
	var trigger_ending: bool = (not show_live_title) and _narrative_stage() >= 3 and not GameState.ending_seen
	var toast_msg: String = ""
	var pilot_facing: int = 0
	if show_live_title:
		pilot.position = DEFAULT_SPAWN
		_title_dismissed = true
		title_box.visible = false
		_title_menu_open = true
	else:
		GameState.session_active = true
		GameState.title_dismissed = true
		_title_dismissed = true
		title_box.visible = false
		_title_menu_open = false

		if sortie_outcome != "":
			GameState.last_sortie_outcome = ""
			GameState.arrival_mode = "default"
			show_moho_debrief = false
			GameState.moho_debrief_pending = false
			trigger_ending = false
			_overgrown_mode = false
			GameState.overgrown_mode = false
			pilot.position = DEFAULT_SPAWN
			pilot_facing = 2
			if sortie_outcome == "victory":
				day_progress = 0.48
				GameState.day_progress = 0.48
				_recall_cool_tint = 0.0
				toast_msg = "Sortie complete — back at Mistilteinn."
			elif sortie_outcome == "recall":
				day_progress = 0.16
				GameState.day_progress = 0.16
				_recall_cool_tint = 1.0
				toast_msg = "Emergency Recall complete — regroup at the Hangar."
		elif arrival == "from_hangar":
			pilot.position = HANGAR_SPAWN
			pilot_facing = 2
			GameState.arrival_mode = "default"
		else:
			pilot.position = DEFAULT_SPAWN
			GameState.arrival_mode = "default"

		if trigger_ending:
			_prepare_ending_atmosphere()
			show_moho_debrief = false
			_ending_open = true
		elif show_moho_debrief:
			GameState.moho_debrief_pending = false
			day_progress = 0.48
			GameState.day_progress = 0.48
			_debrief_open = true

	pilot_camera.reset_smoothing()

	_spawn_perimeter_trees()

	house_canvas.draw.connect(_draw_boarding_house)
	portico_canvas.draw.connect(_draw_boarding_portico)
	greenhouse_canvas.draw.connect(_draw_greenhouse)
	terminal_canvas.draw.connect(_draw_admin_terminal)
	water_fx.draw.connect(_draw_water_fx)
	atmosphere_fx.draw.connect(_draw_atmosphere_fx)
	motes_fx.draw.connect(_draw_motes_fx)
	fishing_fx.draw.connect(_draw_fishing_fx)
	sakura_petals_fx.draw.connect(_draw_sakura_petals)
	dome_rim_fx.draw.connect(_draw_dome_rim_fx)
	dome_lattice_fx.draw.connect(_draw_dome_lattice_fx)
	dome_cracks_fx.draw.connect(_draw_dome_breaches)
	campfire_canvas.draw.connect(_draw_campfire)

	elevator_area.body_entered.connect(_on_elevator_body_entered)
	elevator_area.body_exited.connect(_on_elevator_body_exited)
	fishing_trigger.body_entered.connect(_on_fishing_body_entered)
	fishing_trigger.body_exited.connect(_on_fishing_body_exited)
	npc_talk_trigger.body_entered.connect(_on_npc_body_entered)
	npc_talk_trigger.body_exited.connect(_on_npc_body_exited)
	goro_talk_trigger.body_entered.connect(_on_goro_body_entered)
	goro_talk_trigger.body_exited.connect(_on_goro_body_exited)
	ichigo_talk_trigger.body_entered.connect(_on_ichigo_body_entered)
	ichigo_talk_trigger.body_exited.connect(_on_ichigo_body_exited)
	campfire_trigger.body_entered.connect(_on_campfire_body_entered)
	campfire_trigger.body_exited.connect(_on_campfire_body_exited)
	fishing_minigame.connect("state_changed", _on_fishing_state_changed)
	fishing_minigame.connect("outcome", _on_fishing_outcome)
	fishing_minigame.connect("closed", _on_fishing_closed)
	study_timer.connect("session_finished", _on_study_session_finished)
	bite_alert.visible = false

	_setup_campfire_light_texture()
	_configure_dome_progression()
	_update_atmosphere()
	_apply_campfire_state(_is_campfire_time(), true)
	_redraw_world_art()
	_apply_zero_two_dir(2 if _campfire_lit else 0)
	_apply_pilot_dir(pilot_facing)

	fade_rect.modulate.a = 1.0
	var t: Tween = create_tween()
	if show_live_title:
		t.tween_property(fade_rect, "modulate:a", 0.0, 0.22)
		_start_live_title_overlay()
	else:
		_transitioning = true
		_update_prompts()
		t.tween_property(fade_rect, "modulate:a", 0.0, 0.45)
		t.tween_callback(func() -> void:
			_transitioning = false
			_update_prompts()
			if toast_msg != "":
				_show_toast(toast_msg, 2.8)
			if trigger_ending:
				_start_ending_beat()
			elif show_moho_debrief:
				_show_moho_debrief()
		)
	fishing_fx.queue_redraw()


func _spawn_perimeter_trees() -> void:
	var trunk_shape: RectangleShape2D = RectangleShape2D.new()
	trunk_shape.size = Vector2(16.0, 16.0)
	for i: int in range(TREE_POSITIONS.size()):
		var tpos: Vector2 = TREE_POSITIONS[i]
		var tree: StaticBody2D = StaticBody2D.new()
		tree.name = "Tree_%d" % i
		tree.position = tpos
		tree.collision_mask = 0
		var col: CollisionShape2D = CollisionShape2D.new()
		col.position = Vector2(0.0, -8.0)
		col.shape = trunk_shape
		tree.add_child(col)
		var canopy: Node2D = Node2D.new()
		var variant: int = i % 3
		canopy.draw.connect(_draw_tree_node.bind(canopy, variant))
		tree.add_child(canopy)
		entities.add_child(tree)
		_tree_canopies.append(canopy)


func _unhandled_input(event: InputEvent) -> void:
	if _title_menu_open:
		_handle_live_title_input(event)
		return
	if _ending_open:
		if _is_ending_advance_input(event):
			_advance_ending_beat()
		return
	if not _title_dismissed and _is_wake_input(event):
		_dismiss_title()
	if not _transitioning and not _fishing_open and not _debrief_open and event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_L or key_event.physical_keycode == KEY_L:
				day_progress = fposmod(day_progress + 0.25, 1.0)
				GameState.day_progress = day_progress
				_recall_cool_tint = 0.0
				_update_atmosphere()
				_redraw_world_art()
			elif key_event.keycode == KEY_K or key_event.physical_keycode == KEY_K:
				_sakura_mode = not _sakura_mode
				if _sakura_mode:
					_overgrown_mode = false
					_manual_overgrown_toggle = false
					GameState.overgrown_mode = false
				GameState.sakura_mode = _sakura_mode
				_recall_cool_tint = 0.0
				_update_atmosphere()
				_redraw_world_art()
			elif key_event.keycode == KEY_J or key_event.physical_keycode == KEY_J:
				_overgrown_mode = not _overgrown_mode
				_manual_overgrown_toggle = _overgrown_mode
				if _overgrown_mode:
					_sakura_mode = false
					GameState.sakura_mode = false
				GameState.overgrown_mode = _overgrown_mode
				_recall_cool_tint = 0.0
				_update_atmosphere()
				_redraw_world_art()
			elif key_event.keycode == KEY_T or key_event.physical_keycode == KEY_T:
				study_timer.call("toggle_panel")


func _physics_process(delta: float) -> void:
	if _transitioning:
		pilot.velocity = Vector2.ZERO
		return

	if _title_menu_open:
		pilot.velocity = Vector2.ZERO
		pilot_visual.position.y = 0.0
		return

	if _ending_open:
		pilot.velocity = Vector2.ZERO
		pilot_visual.position.y = 0.0
		return

	if _fishing_open:
		pilot.velocity = Vector2.ZERO
		pilot_visual.position.y = 0.0
		if _fish_state == FishState.FISH_BITE:
			_bite_elapsed += delta
		fishing_fx.queue_redraw()
		return

	if _debrief_open:
		pilot.velocity = Vector2.ZERO
		pilot_visual.position.y = 0.0
		if npc_bubble.visible and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dash")):
			_dismiss_moho_debrief()
		return

	var interact_pressed: bool = Input.is_action_just_pressed("interact")
	if interact_pressed:
		if not _title_dismissed:
			_dismiss_title()
		if _in_elevator:
			_enter_hangar()
			return
		if _in_fishing_zone:
			_start_fishing()
			return
		if _in_campfire_zone and _campfire_lit:
			_interact_campfire()
			return
		if _in_npc_zone:
			_talk_to_zero_two()
			return
		if _in_goro_zone:
			_talk_to_goro()
			return
		if _in_ichigo_zone:
			_talk_to_ichigo()
			return

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not _title_dismissed and input_dir != Vector2.ZERO:
		_dismiss_title()

	pilot.velocity = pilot.velocity.move_toward(input_dir * pilot_speed, pilot_accel * delta)
	pilot.move_and_slide()

	if input_dir != Vector2.ZERO:
		if absf(input_dir.x) >= absf(input_dir.y):
			_apply_pilot_dir(1 if input_dir.x < 0.0 else 2)
		else:
			_apply_pilot_dir(3 if input_dir.y < 0.0 else 0)
		_walk_time += delta * 12.0
		pilot_visual.position.y = -roundf(absf(sin(_walk_time)) * 1.6)
	else:
		_walk_time = 0.0
		pilot_visual.position.y = 0.0


func _process(delta: float) -> void:
	_anim_time += delta
	elevator_led.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_anim_time * 3.0))

	if not _transitioning and day_cycle_seconds > 0.0:
		day_progress = fposmod(day_progress + delta / day_cycle_seconds, 1.0)
	_update_atmosphere()

	if _narrative_stage() != _last_dome_stage:
		_configure_dome_progression()
		_redraw_world_art()

	var want_fire: bool = _is_campfire_time()
	if want_fire != _campfire_lit:
		_apply_campfire_state(want_fire, false)

	if _roast_skewer_timer > 0.0:
		_roast_skewer_timer = maxf(_roast_skewer_timer - delta, 0.0)
		if _roast_skewer_timer <= 0.0:
			campfire_canvas.queue_redraw()

	if _campfire_lit:
		campfire_light.energy = 0.94 + 0.08 * sin(_anim_time * 9.5) + 0.05 * sin(_anim_time * 17.3)
		_campfire_accum += delta
		if _campfire_accum >= 0.09:
			_campfire_accum = 0.0
			_campfire_frame = (_campfire_frame + 1) % 64
			campfire_canvas.queue_redraw()

	if (
		absf(_window_glow - _last_visual_glow) >= 0.02
		or absf(_sunset_shimmer - _last_visual_sunset) >= 0.02
		or absf(_dusk_glint - _last_visual_dusk) >= 0.02
		or _sakura_mode != _last_visual_sakura
		or _overgrown_mode != _last_visual_overgrown
	):
		_redraw_world_art()

	if _mote_alpha > 0.01:
		_mote_accum += delta
		if _mote_accum >= 0.06:
			_mote_accum = 0.0
			motes_fx.queue_redraw()

	if _sakura_mode:
		_petal_accum += delta
		if _petal_accum >= 0.033:
			_petal_accum = 0.0
			sakura_petals_fx.queue_redraw()

	_fx_accum += delta
	if _fx_accum >= 0.24:
		_fx_accum -= 0.24
		_fx_step = (_fx_step + 1) % 64
		var breath_step: int = floori(float(_fx_step) / 4.0) % 2
		var goro_breath: int = floori(float(_fx_step + 2) / 4.0) % 2
		var ichigo_breath: int = floori(float(_fx_step + 1) / 4.0) % 2
		zero_two_visual.position.y = float(-breath_step)
		goro_visual.position.y = float(-goro_breath)
		ichigo_visual.position.y = float(-ichigo_breath)
		water_fx.queue_redraw()
		if _sunset_shimmer > 0.01 or _dusk_glint > 0.01:
			atmosphere_fx.queue_redraw()
		if _fish_state == FishState.FISH_IDLE and not _fish_settling:
			fishing_fx.queue_redraw()
		var next_led_on: bool = (not _overgrown_mode) and ((_fx_step % 8) < 5)
		if next_led_on != _cam_led_on:
			_cam_led_on = next_led_on
			dome_rim_fx.queue_redraw()

	if npc_bubble.visible:
		_position_bubble_to_anchor()

	_update_zero_two_facing()


func _redraw_world_art() -> void:
	_last_visual_glow = _window_glow
	_last_visual_sunset = _sunset_shimmer
	_last_visual_dusk = _dusk_glint
	_last_visual_sakura = _sakura_mode
	_last_visual_overgrown = _overgrown_mode
	queue_redraw()
	house_canvas.queue_redraw()
	portico_canvas.queue_redraw()
	greenhouse_canvas.queue_redraw()
	terminal_canvas.queue_redraw()
	atmosphere_fx.queue_redraw()
	motes_fx.queue_redraw()
	sakura_petals_fx.queue_redraw()
	water_fx.queue_redraw()
	dome_rim_fx.queue_redraw()
	dome_lattice_fx.queue_redraw()
	dome_cracks_fx.queue_redraw()
	campfire_canvas.queue_redraw()
	for canopy: Node2D in _tree_canopies:
		if is_instance_valid(canopy):
			canopy.queue_redraw()


func _update_zero_two_facing() -> void:
	var to_pilot: Vector2 = pilot.position - zero_two_npc.position
	var dist: float = to_pilot.length()
	var target_dir: int = 2 if _campfire_lit else 0
	if dist <= 48.0 and dist > 1.0:
		if absf(to_pilot.x) >= absf(to_pilot.y):
			target_dir = 1 if to_pilot.x < 0.0 else 2
		else:
			target_dir = 3 if to_pilot.y < 0.0 else 0
	_apply_zero_two_dir(target_dir)


func _apply_zero_two_dir(dir: int) -> void:
	if _zero_two_dir == dir:
		return
	_zero_two_dir = dir
	zero_two_sprite.region_rect = ZERO_TWO_REGIONS[dir]
	zero_two_sprite.offset = ZERO_TWO_OFFSETS[dir]


func _apply_pilot_dir(dir: int) -> void:
	if _pilot_dir == dir:
		return
	_pilot_dir = dir
	pilot_sprite.region_rect = HIRO_REGIONS[dir]
	pilot_sprite.offset = HIRO_OFFSETS[dir]


func _face_pilot_toward(world_target: Vector2) -> void:
	var delta_vec: Vector2 = world_target - pilot.position
	if delta_vec.length() <= 1.0:
		return
	if absf(delta_vec.x) >= absf(delta_vec.y):
		_apply_pilot_dir(1 if delta_vec.x < 0.0 else 2)
	else:
		_apply_pilot_dir(3 if delta_vec.y < 0.0 else 0)


func _is_wake_input(event: InputEvent) -> bool:
	return (
		event.is_action_pressed("move_up")
		or event.is_action_pressed("move_down")
		or event.is_action_pressed("move_left")
		or event.is_action_pressed("move_right")
		or event.is_action_pressed("interact")
	)


func _dismiss_title() -> void:
	_title_dismissed = true
	var t: Tween = create_tween()
	t.tween_property(title_box, "modulate:a", 0.0, 0.4)
	t.tween_callback(title_box.hide)


func _on_elevator_body_entered(body: Node) -> void:
	if body == pilot:
		_in_elevator = true
		_update_prompts()


func _on_elevator_body_exited(body: Node) -> void:
	if body == pilot:
		_in_elevator = false
		_update_prompts()


func _on_fishing_body_entered(body: Node) -> void:
	if body == pilot:
		_in_fishing_zone = true
		_update_prompts()


func _on_fishing_body_exited(body: Node) -> void:
	if body == pilot:
		_in_fishing_zone = false
		_update_prompts()


func _on_npc_body_entered(body: Node) -> void:
	if body == pilot:
		_in_npc_zone = true
		_update_prompts()


func _on_npc_body_exited(body: Node) -> void:
	if body == pilot:
		_in_npc_zone = false
		_update_prompts()


func _on_goro_body_entered(body: Node) -> void:
	if body == pilot:
		_in_goro_zone = true
		_update_prompts()


func _on_goro_body_exited(body: Node) -> void:
	if body == pilot:
		_in_goro_zone = false
		_update_prompts()


func _on_ichigo_body_entered(body: Node) -> void:
	if body == pilot:
		_in_ichigo_zone = true
		_update_prompts()


func _on_ichigo_body_exited(body: Node) -> void:
	if body == pilot:
		_in_ichigo_zone = false
		_update_prompts()


func _on_campfire_body_entered(body: Node) -> void:
	if body == pilot:
		_in_campfire_zone = true
		_update_prompts()


func _on_campfire_body_exited(body: Node) -> void:
	if body == pilot:
		_in_campfire_zone = false
		_update_prompts()


func _update_prompts() -> void:
	var idle_free: bool = not _fishing_open and not _debrief_open and not _ending_open and not _title_menu_open and not _transitioning
	elevator_prompt.visible = _in_elevator and idle_free
	fishing_prompt.visible = _in_fishing_zone and idle_free
	campfire_prompt.visible = _in_campfire_zone and _campfire_lit and not _in_fishing_zone and idle_free
	npc_prompt.visible = _in_npc_zone and not _in_fishing_zone and not (campfire_prompt.visible) and idle_free
	goro_prompt.visible = _in_goro_zone and not _in_fishing_zone and not (campfire_prompt.visible) and not _in_npc_zone and idle_free
	ichigo_prompt.visible = _in_ichigo_zone and not _in_elevator and not _in_fishing_zone and not (campfire_prompt.visible) and not _in_npc_zone and not _in_goro_zone and idle_free


func _check_clear_post_sortie() -> void:
	if not _zt_welcome_pending and not _goro_welcome_pending and not _ichigo_welcome_pending:
		GameState.post_sortie_pending = false


func _talk_to_zero_two() -> void:
	_face_pilot_toward(zero_two_npc.position)
	if _zt_welcome_pending:
		_zt_welcome_pending = false
		_check_clear_post_sortie()
		var welcome: String = _stage_pick(ZEROTWO_SORTIE_STAGE1, ZEROTWO_SORTIE_STAGE2, ZEROTWO_SORTIE_STAGE3)
		_show_npc_bubble(welcome, 3.6, zero_two_npc.position)
		return
	var pool: Array[String] = _select_npc_pool(
		ZEROTWO_OVERGROWN_LINES,
		ZEROTWO_STAGE0_LINES, ZEROTWO_STAGE1_LINES, ZEROTWO_STAGE2_LINES, ZEROTWO_STAGE3_LINES,
		ZEROTWO_POST_ENDING_DAY,
		ZEROTWO_NIGHT_STAGE0, ZEROTWO_NIGHT_STAGE1, ZEROTWO_NIGHT_STAGE2, ZEROTWO_NIGHT_STAGE3
	)
	var line: String = pool[_npc_line_idx % pool.size()]
	_npc_line_idx = (_npc_line_idx + 1) % 12
	_show_npc_bubble(line, 3.2, zero_two_npc.position)


func _talk_to_goro() -> void:
	_face_pilot_toward(goro_npc.position)
	if _goro_welcome_pending:
		_goro_welcome_pending = false
		_check_clear_post_sortie()
		var welcome: String = _stage_pick(GORO_SORTIE_STAGE1, GORO_SORTIE_STAGE2, GORO_SORTIE_STAGE3)
		_show_npc_bubble(welcome, 3.6, goro_npc.position)
		return
	var pool: Array[String] = _select_npc_pool(
		GORO_OVERGROWN_LINES,
		GORO_STAGE0_LINES, GORO_STAGE1_LINES, GORO_STAGE2_LINES, GORO_STAGE3_LINES,
		GORO_POST_ENDING_DAY,
		GORO_NIGHT_STAGE0, GORO_NIGHT_STAGE1, GORO_NIGHT_STAGE2, GORO_NIGHT_STAGE3
	)
	var line: String = pool[_goro_line_idx % pool.size()]
	_goro_line_idx = (_goro_line_idx + 1) % 12
	_show_npc_bubble(line, 3.2, goro_npc.position)


func _talk_to_ichigo() -> void:
	_face_pilot_toward(ichigo_npc.position)
	if _ichigo_welcome_pending:
		_ichigo_welcome_pending = false
		_check_clear_post_sortie()
		var welcome: String = _stage_pick(ICHIGO_SORTIE_STAGE1, ICHIGO_SORTIE_STAGE2, ICHIGO_SORTIE_STAGE3)
		_show_npc_bubble(welcome, 3.6, ichigo_npc.position)
		return
	var pool: Array[String] = _select_npc_pool(
		ICHIGO_OVERGROWN_LINES,
		ICHIGO_STAGE0_LINES, ICHIGO_STAGE1_LINES, ICHIGO_STAGE2_LINES, ICHIGO_STAGE3_LINES,
		ICHIGO_POST_ENDING_DAY,
		ICHIGO_NIGHT_STAGE0, ICHIGO_NIGHT_STAGE1, ICHIGO_NIGHT_STAGE2, ICHIGO_NIGHT_STAGE3
	)
	var line: String = pool[_ichigo_line_idx % pool.size()]
	_ichigo_line_idx = (_ichigo_line_idx + 1) % 12
	_show_npc_bubble(line, 3.2, ichigo_npc.position)


func _select_npc_pool(
	overgrown: Array[String],
	s0: Array[String], s1: Array[String], s2: Array[String], s3: Array[String],
	post_end_day: Array[String],
	n0: Array[String], n1: Array[String], n2: Array[String], n3: Array[String]
) -> Array[String]:
	if _overgrown_mode and _manual_overgrown_toggle:
		return overgrown
	if _campfire_lit:
		return _stage_lines(n0, n1, n2, n3)
	if _narrative_stage() >= 3 and GameState.ending_seen:
		return post_end_day
	return _stage_lines(s0, s1, s2, s3)


func _narrative_stage() -> int:
	if GameState.ending_seen or GameState.campaign_stage >= 4:
		return 3
	if GameState.campaign_stage == 3:
		return 2
	if GameState.campaign_stage >= 1:
		return 1
	return 0


func _stage_lines(stage0: Array[String], stage1: Array[String], stage2: Array[String], stage3: Array[String]) -> Array[String]:
	var ns: int = _narrative_stage()
	if ns >= 3:
		return stage3
	if ns == 2:
		return stage2
	if ns == 1:
		return stage1
	return stage0


func _stage_pick(stage1: String, stage2: String, stage3: String) -> String:
	var ns: int = _narrative_stage()
	if ns >= 3:
		return stage3
	if ns == 2:
		return stage2
	return stage1


func _position_bubble_to_anchor() -> void:
	var bubble_size: Vector2 = npc_bubble.size
	var screen_pos: Vector2 = get_canvas_transform() * _bubble_world_anchor
	var bx: float = clampf(roundf(screen_pos.x - bubble_size.x / 2.0), 8.0, 632.0 - bubble_size.x)
	var by: float = clampf(roundf(screen_pos.y - 38.0 - bubble_size.y), 24.0, 344.0 - bubble_size.y)
	npc_bubble.position = Vector2(bx, by)


func _show_npc_bubble(line: String, hold_time: float, anchor: Vector2) -> void:
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble_world_anchor = anchor
	npc_bubble_label.text = line
	npc_bubble.visible = true
	npc_bubble.modulate.a = 1.0
	npc_bubble.reset_size()
	npc_bubble.size = npc_bubble.get_combined_minimum_size()
	_position_bubble_to_anchor()
	_bubble_tween = create_tween()
	_bubble_tween.tween_interval(hold_time)
	_bubble_tween.tween_property(npc_bubble, "modulate:a", 0.0, 0.35)
	_bubble_tween.tween_callback(npc_bubble.hide)


func _show_moho_debrief() -> void:
	if _bubble_tween:
		_bubble_tween.kill()
	_update_prompts()
	_bubble_world_anchor = zero_two_npc.position
	npc_bubble_label.text = _stage_pick(ZEROTWO_DEBRIEF_STAGE1, ZEROTWO_DEBRIEF_STAGE2, ZEROTWO_DEBRIEF_STAGE3)
	npc_bubble.visible = true
	npc_bubble.modulate.a = 1.0
	npc_bubble.reset_size()
	npc_bubble.size = npc_bubble.get_combined_minimum_size()
	_position_bubble_to_anchor()


func _dismiss_moho_debrief() -> void:
	_debrief_open = false
	npc_bubble.visible = false
	_update_prompts()


func _prepare_ending_atmosphere() -> void:
	GameState.ending_seen = true
	GameState.moho_debrief_pending = false
	GameState.arrival_mode = "default"
	GameState.day_progress = 0.56
	GameState.overgrown_mode = false
	GameState.save_progress()
	_overgrown_mode = false
	day_progress = 0.56


func _start_live_title_overlay() -> void:
	_title_menu_open = true
	_title_menu_closing = false
	_title_confirm_new = false
	_title_selected = 0
	var has_progress: bool = GameState.has_save_file() and (GameState.campaign_stage > 0 or GameState.sorties_cleared > 0)
	if has_progress:
		_title_options = ["continue", "new_run", "quit"]
	else:
		_title_options = ["start", "quit"]
	_title_option_rows.clear()
	_title_option_labels.clear()
	_update_prompts()

	_title_overlay_layer = CanvasLayer.new()
	_title_overlay_layer.layer = 2
	add_child(_title_overlay_layer)

	_title_overlay_root = Control.new()
	_title_overlay_root.offset_right = 640.0
	_title_overlay_root.offset_bottom = 360.0
	_title_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay_root.modulate.a = 0.0
	_title_overlay_layer.add_child(_title_overlay_root)

	_title_backdrop = Control.new()
	_title_backdrop.offset_right = 640.0
	_title_backdrop.offset_bottom = 360.0
	_title_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_backdrop.draw.connect(_draw_live_title_backdrop)
	_title_overlay_root.add_child(_title_backdrop)
	_title_backdrop.queue_redraw()

	var main_title: Label = Label.new()
	main_title.offset_top = 42.0
	main_title.offset_right = 640.0
	main_title.offset_bottom = 70.0
	main_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	main_title.add_theme_font_size_override("font_size", 16)
	main_title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	main_title.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.96))
	main_title.add_theme_constant_override("outline_size", 4)
	main_title.text = "MISTILTEINN"
	_title_overlay_root.add_child(main_title)

	var sub_title: Label = Label.new()
	sub_title.offset_top = 69.0
	sub_title.offset_right = 640.0
	sub_title.offset_bottom = 84.0
	sub_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_title.add_theme_font_size_override("font_size", 8)
	sub_title.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98, 0.92))
	sub_title.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.92))
	sub_title.add_theme_constant_override("outline_size", 2)
	sub_title.text = "PLANTATION 13  ·  BIRDCAGE"
	_title_overlay_root.add_child(sub_title)

	var base_y: float = 248.0 if _title_options.size() == 3 else 264.0
	for i: int in range(_title_options.size()):
		var row: Control = Control.new()
		row.offset_left = 210.0
		row.offset_top = base_y + float(i) * 24.0
		row.offset_right = 430.0
		row.offset_bottom = base_y + float(i) * 24.0 + 22.0
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_entered.connect(_on_live_title_hovered.bind(i))
		row.gui_input.connect(_on_live_title_gui_input.bind(i))
		_title_overlay_root.add_child(row)

		var lbl: Label = Label.new()
		lbl.offset_right = 220.0
		lbl.offset_bottom = 22.0
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.95))
		lbl.add_theme_constant_override("outline_size", 3)
		row.add_child(lbl)

		_title_option_rows.append(row)
		_title_option_labels.append(lbl)

	var hint: Label = Label.new()
	hint.offset_top = 336.0
	hint.offset_right = 640.0
	hint.offset_bottom = 352.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.72, 0.84, 0.95, 0.72))
	hint.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.88))
	hint.add_theme_constant_override("outline_size", 2)
	hint.text = "W/S · ↑/↓   E / SPACE / ENTER / CLICK"
	_title_overlay_root.add_child(hint)

	_refresh_live_title_labels()
	_title_overlay_tween = create_tween()
	_title_overlay_tween.tween_property(_title_overlay_root, "modulate:a", 1.0, 0.30)


func _draw_live_title_backdrop() -> void:
	# Subtle translucent top/bottom edge gradients only (alpha 0.25..0.42 max), keeping the courtyard alive.
	var top_steps: int = 8
	for i: int in range(top_steps):
		var frac: float = 1.0 - float(i) / float(top_steps)
		var alpha: float = 0.38 * frac * frac
		_title_backdrop.draw_rect(Rect2(0.0, float(i * 14), 640.0, 14.0), Color(0.03, 0.05, 0.09, alpha))
	var bot_steps: int = 10
	for i: int in range(bot_steps):
		var frac: float = float(i + 1) / float(bot_steps)
		var alpha: float = 0.42 * frac * frac
		_title_backdrop.draw_rect(Rect2(0.0, 220.0 + float(i * 14), 640.0, 14.0), Color(0.03, 0.05, 0.09, alpha))

	# Faint interlocking Jian twin-wing hairline accent above the title.
	var wing_blue: Color = Color(0.23, 0.51, 0.96, 0.40)
	var wing_cyan: Color = Color(0.0, 0.90, 1.0, 0.36)
	var left_wing: PackedVector2Array = PackedVector2Array([
		Vector2(282, 30), Vector2(300, 20), Vector2(318, 34), Vector2(306, 38), Vector2(290, 29),
	])
	var right_wing: PackedVector2Array = PackedVector2Array([
		Vector2(358, 30), Vector2(340, 20), Vector2(322, 34), Vector2(334, 38), Vector2(350, 29),
	])
	_title_backdrop.draw_polyline(left_wing, wing_blue, 1.0)
	_title_backdrop.draw_polyline(right_wing, wing_cyan, 1.0)
	_title_backdrop.draw_rect(Rect2(319, 32, 2, 2), Color(0.0, 0.90, 1.0, 0.55))
	_title_backdrop.draw_rect(Rect2(204, 76, 34, 1), Color(0.23, 0.51, 0.96, 0.34))
	_title_backdrop.draw_rect(Rect2(402, 76, 34, 1), Color(0.0, 0.90, 1.0, 0.34))


func _handle_live_title_input(event: InputEvent) -> void:
	if _title_menu_closing or not (event is InputEventKey):
		return
	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	var code: int = key_ev.keycode
	var phys: int = key_ev.physical_keycode
	if code == KEY_W or phys == KEY_W or code == KEY_UP:
		_move_live_title_selection(-1)
	elif code == KEY_S or phys == KEY_S or code == KEY_DOWN:
		_move_live_title_selection(1)
	elif code == KEY_ESCAPE:
		if _title_confirm_new:
			_title_confirm_new = false
			_refresh_live_title_labels()
	elif code == KEY_E or phys == KEY_E or code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER:
		_activate_live_title_option(_title_selected)


func _on_live_title_hovered(index: int) -> void:
	if _title_menu_closing or index == _title_selected:
		return
	_title_selected = index
	if _title_options[index] != "new_run":
		_title_confirm_new = false
	_refresh_live_title_labels()


func _on_live_title_gui_input(event: InputEvent, index: int) -> void:
	if _title_menu_closing or not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_title_selected = index
		_refresh_live_title_labels()
		_activate_live_title_option(index)


func _move_live_title_selection(step: int) -> void:
	var count: int = _title_options.size()
	if count <= 0:
		return
	var next_idx: int = posmod(_title_selected + step, count)
	if next_idx != _title_selected:
		_title_selected = next_idx
		if _title_options[_title_selected] != "new_run":
			_title_confirm_new = false
		_refresh_live_title_labels()


func _refresh_live_title_labels() -> void:
	for i: int in range(_title_options.size()):
		var opt_id: String = _title_options[i]
		var lbl: Label = _title_option_labels[i]
		var is_sel: bool = (i == _title_selected)
		if opt_id == "new_run" and _title_confirm_new:
			lbl.text = "▸ Confirm New Run? ◂" if is_sel else "Confirm New Run?"
			lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.48, 1.0))
			continue
		var base_text: String = "Start"
		if opt_id == "continue":
			base_text = "Continue"
		elif opt_id == "new_run":
			base_text = "New Run"
		elif opt_id == "quit":
			base_text = "Quit"
		lbl.text = "▸ %s ◂" % base_text if is_sel else base_text
		lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0) if is_sel else Color(0.76, 0.84, 0.94, 0.88))


func _activate_live_title_option(index: int) -> void:
	if _title_menu_closing or index < 0 or index >= _title_options.size():
		return
	var opt_id: String = _title_options[index]
	if opt_id == "continue" or opt_id == "start":
		_title_menu_closing = true
		GameState.session_active = true
		GameState.title_dismissed = true
		if _title_overlay_tween:
			_title_overlay_tween.kill()
		_title_overlay_tween = create_tween()
		_title_overlay_tween.tween_property(_title_overlay_root, "modulate:a", 0.0, 0.35)
		_title_overlay_tween.tween_callback(_finish_live_title_dismiss)
	elif opt_id == "new_run":
		if not _title_confirm_new:
			_title_confirm_new = true
			_refresh_live_title_labels()
			return
		_title_menu_closing = true
		_transitioning = true
		GameState.reset_progress()
		GameState.session_active = true
		GameState.title_dismissed = true
		Engine.time_scale = 1.0
		if _title_overlay_tween:
			_title_overlay_tween.kill()
		_title_overlay_tween = create_tween()
		_title_overlay_tween.set_parallel(true)
		_title_overlay_tween.tween_property(_title_overlay_root, "modulate:a", 0.0, 0.25)
		_title_overlay_tween.tween_property(fade_rect, "modulate:a", 1.0, 0.25)
		_title_overlay_tween.chain().set_parallel(false)
		_title_overlay_tween.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn"))
	elif opt_id == "quit":
		get_tree().quit()


func _finish_live_title_dismiss() -> void:
	if _title_overlay_layer != null and is_instance_valid(_title_overlay_layer):
		_title_overlay_layer.queue_free()
	_title_overlay_layer = null
	_title_overlay_root = null
	_title_backdrop = null
	_title_option_rows.clear()
	_title_option_labels.clear()
	_title_menu_open = false
	_title_menu_closing = false
	_title_confirm_new = false
	if _narrative_stage() >= 3 and not GameState.ending_seen:
		_prepare_ending_atmosphere()
		_update_atmosphere()
		_redraw_world_art()
		_ending_open = true
		_start_ending_beat()
		return
	_update_prompts()


func _is_ending_advance_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			var code: int = key_ev.keycode
			var phys: int = key_ev.physical_keycode
			if code == KEY_E or phys == KEY_E or code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER:
				return true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			return true
	return false


func _start_ending_beat() -> void:
	_ending_step = 0
	_ending_closing = false
	_ending_lock = false
	_update_prompts()

	_ending_layer = CanvasLayer.new()
	_ending_layer.layer = 2
	add_child(_ending_layer)

	_ending_root = Control.new()
	_ending_root.offset_right = 640.0
	_ending_root.offset_bottom = 360.0
	_ending_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.modulate.a = 0.0
	_ending_layer.add_child(_ending_root)

	var top_bar: ColorRect = ColorRect.new()
	top_bar.offset_right = 640.0
	top_bar.offset_bottom = 44.0
	top_bar.color = Color(0.03, 0.05, 0.09, 0.88)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(top_bar)

	var top_line: ColorRect = ColorRect.new()
	top_line.offset_top = 44.0
	top_line.offset_right = 640.0
	top_line.offset_bottom = 45.0
	top_line.color = Color(0.35, 0.72, 0.90, 0.24)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(top_line)

	var bottom_bar: ColorRect = ColorRect.new()
	bottom_bar.offset_top = 300.0
	bottom_bar.offset_right = 640.0
	bottom_bar.offset_bottom = 360.0
	bottom_bar.color = Color(0.03, 0.05, 0.09, 0.90)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(bottom_bar)

	var bottom_line: ColorRect = ColorRect.new()
	bottom_line.offset_top = 299.0
	bottom_line.offset_right = 640.0
	bottom_line.offset_bottom = 300.0
	bottom_line.color = Color(0.35, 0.72, 0.90, 0.24)
	bottom_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(bottom_line)

	_ending_line_label = Label.new()
	_ending_line_label.offset_left = 36.0
	_ending_line_label.offset_top = 308.0
	_ending_line_label.offset_right = 604.0
	_ending_line_label.offset_bottom = 348.0
	_ending_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ending_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_line_label.add_theme_font_size_override("font_size", 8)
	_ending_line_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92, 1.0))
	_ending_line_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.07, 0.95))
	_ending_line_label.add_theme_constant_override("outline_size", 2)
	_ending_line_label.text = ENDING_LINES[0]
	_ending_root.add_child(_ending_line_label)

	_ending_hint_label = Label.new()
	_ending_hint_label.offset_left = 516.0
	_ending_hint_label.offset_top = 342.0
	_ending_hint_label.offset_right = 626.0
	_ending_hint_label.offset_bottom = 356.0
	_ending_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ending_hint_label.add_theme_font_size_override("font_size", 7)
	_ending_hint_label.add_theme_color_override("font_color", Color(0.62, 0.80, 0.94, 0.72))
	_ending_hint_label.text = "E / SPACE ▸"
	_ending_root.add_child(_ending_hint_label)

	_ending_final_label = Label.new()
	_ending_final_label.offset_top = 166.0
	_ending_final_label.offset_right = 640.0
	_ending_final_label.offset_bottom = 194.0
	_ending_final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_final_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ending_final_label.add_theme_font_size_override("font_size", 11)
	_ending_final_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	_ending_final_label.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.11, 0.96))
	_ending_final_label.add_theme_constant_override("outline_size", 3)
	_ending_final_label.text = "— HẾT HỒI I —"
	_ending_final_label.modulate.a = 0.0
	_ending_root.add_child(_ending_final_label)

	_ending_tween = create_tween()
	_ending_tween.tween_property(_ending_root, "modulate:a", 1.0, 0.45)


func _advance_ending_beat() -> void:
	if _ending_closing or _ending_lock or _ending_root == null:
		return
	_ending_step += 1
	if _ending_step < ENDING_LINES.size():
		_ending_lock = true
		if _ending_tween:
			_ending_tween.kill()
		var next_text: String = ENDING_LINES[_ending_step]
		_ending_tween = create_tween()
		_ending_tween.tween_property(_ending_line_label, "modulate:a", 0.0, 0.14)
		_ending_tween.tween_callback(func() -> void: _ending_line_label.text = next_text)
		_ending_tween.tween_property(_ending_line_label, "modulate:a", 1.0, 0.18)
		_ending_tween.tween_callback(func() -> void: _ending_lock = false)
		return

	_ending_closing = true
	if _ending_tween:
		_ending_tween.kill()
	_ending_tween = create_tween()
	_ending_tween.set_parallel(true)
	_ending_tween.tween_property(_ending_line_label, "modulate:a", 0.0, 0.25)
	_ending_tween.tween_property(_ending_hint_label, "modulate:a", 0.0, 0.20)
	_ending_tween.chain().set_parallel(false)
	_ending_tween.tween_property(_ending_final_label, "modulate:a", 1.0, 0.45)
	_ending_tween.tween_interval(1.50)
	_ending_tween.tween_property(_ending_root, "modulate:a", 0.0, 0.55)
	_ending_tween.tween_callback(_finish_ending_beat)


func _finish_ending_beat() -> void:
	if _ending_layer != null and is_instance_valid(_ending_layer):
		_ending_layer.queue_free()
	_ending_layer = null
	_ending_root = null
	_ending_line_label = null
	_ending_hint_label = null
	_ending_final_label = null
	_ending_open = false
	_ending_closing = false
	_ending_lock = false
	_update_prompts()


func _start_fishing() -> void:
	_fishing_open = true
	_fish_state = FishState.FISH_WAITING
	_fish_settling = false
	pilot.velocity = Vector2.ZERO
	pilot.position = PIER_FISH_SPOT
	_apply_pilot_dir(1)
	_walk_time = 0.0
	pilot_visual.position.y = 0.0
	bite_alert.visible = false
	_update_prompts()
	fishing_fx.queue_redraw()
	fishing_minigame.call("open")


func _on_fishing_state_changed(phase_name: String) -> void:
	if phase_name == "wait":
		_fish_state = FishState.FISH_WAITING
		_fish_settling = false
	elif phase_name == "hook":
		_fish_state = FishState.FISH_BITE
		_fish_settling = false
		_bite_elapsed = 0.0
	elif phase_name == "reel":
		_fish_state = FishState.FISH_BITE
		_fish_settling = false
	elif phase_name == "catch":
		_fish_state = FishState.FISH_IDLE
		_fish_settling = true
	else:
		_fish_state = FishState.FISH_IDLE
		_fish_settling = false
	fishing_fx.queue_redraw()


func _on_fishing_outcome(caught: bool, _fish_name: String, _rarity: String) -> void:
	if caught:
		_catch_count = GameState.fish_caught
		GameState.save_progress()
		_show_catch_counter()
		var react_idx: int = randi() % NPC_CATCH_LINES.size()
		_show_npc_bubble(NPC_CATCH_LINES[react_idx], 2.6, zero_two_npc.position)
	else:
		_show_npc_bubble(NPC_MISS_LINE, 2.6, zero_two_npc.position)


func _on_fishing_closed() -> void:
	_fishing_open = false
	_fish_settling = false
	_fish_state = FishState.FISH_IDLE
	bite_alert.visible = false
	_update_prompts()
	fishing_fx.queue_redraw()


func _show_catch_counter() -> void:
	catch_count_label.text = "Đã câu: %d" % _catch_count
	catch_count_label.visible = true
	catch_count_label.modulate.a = 1.0
	if _count_tween:
		_count_tween.kill()
	_count_tween = create_tween()
	_count_tween.tween_interval(1.5)
	_count_tween.tween_property(catch_count_label, "modulate:a", 0.0, 0.5)
	_count_tween.tween_callback(catch_count_label.hide)


func _resolve_hangar_deploy_scene() -> String:
	var stage_idx: int = posmod(maxi(GameState.campaign_stage, 0), 5)
	match stage_idx:
		1:
			return "res://scenes/ep3_cavern_test.tscn"
		2:
			return "res://scenes/ep4_worm_sortie.tscn"
		4:
			return "res://scenes/ep8_acid_sortie.tscn"
		_:
			return "res://scenes/magma_wastes.tscn"


func _enter_hangar() -> void:
	if _fishing_open or _fish_state != FishState.FISH_IDLE:
		return
	_transitioning = true
	_update_prompts()
	GameState.day_progress = day_progress
	GameState.sakura_mode = _sakura_mode
	GameState.overgrown_mode = _overgrown_mode
	GameState.catch_count = _catch_count
	GameState.arrival_mode = "from_mistilteinn"
	Engine.time_scale = 1.0
	var target_scene: String = "res://scenes/hangar.tscn"
	var t: Tween = create_tween()
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.25)
	t.tween_callback(func() -> void: get_tree().change_scene_to_file(target_scene))


# --- Seasonal / Lighting Palette Helpers ---

func _current_canopy_colors() -> Array[Color]:
	if _overgrown_mode:
		return [TREE_LIGHT_OVERGROWN, TREE_DARK_OVERGROWN]
	if _sakura_mode:
		return [TREE_LIGHT_SAKURA, TREE_DARK_SAKURA]
	var blend: float = _sunset_shimmer
	return [
		TREE_LIGHT_DAY.lerp(TREE_LIGHT_SUNSET, blend),
		TREE_DARK_DAY.lerp(TREE_DARK_SUNSET, blend),
	]


func _current_lake_colors() -> Array[Color]:
	if _overgrown_mode:
		return [LAKE_MAIN_OVERGROWN, LAKE_RIM_OVERGROWN, LAKE_DEEP_OVERGROWN]
	if _sakura_mode:
		return [LAKE_MAIN_SAKURA, LAKE_RIM_SAKURA, LAKE_DEEP_SAKURA]
	var blend: float = _sunset_shimmer
	return [
		LAKE_MAIN_DAY.lerp(LAKE_MAIN_SUNSET, blend),
		LAKE_RIM_DAY.lerp(LAKE_RIM_SUNSET, blend),
		LAKE_DEEP_DAY.lerp(LAKE_DEEP_SUNSET, blend),
	]


func _current_window_color() -> Color:
	if _overgrown_mode:
		return WINDOW_UNLIT
	var em: float = smoothstep(0.18, 0.55, _window_glow)
	return WINDOW_DAY.lerp(WINDOW_GLOW, em)


# --- Static Ground, Paths, Water Channel, Bridge & Lake ---

func _draw() -> void:
	_draw_meadow_grass()
	_draw_dirt_paths()
	_draw_water_channel_and_bridge()
	_draw_forest_lake_and_pier()
	_draw_dome_rim_back()


func _draw_meadow_grass() -> void:
	var base_col: Color = GRASS_OVERGROWN if _overgrown_mode else (GRASS_SAKURA if _sakura_mode else GRASS_DAY)
	var sun_col: Color = GRASS_SUN_OVERGROWN if _overgrown_mode else (GRASS_SUN_SAKURA if _sakura_mode else GRASS_SUN_DAY)
	var shade_col: Color = GRASS_SHADE_OVERGROWN if _overgrown_mode else (GRASS_SHADE_SAKURA if _sakura_mode else GRASS_SHADE_DAY)

	draw_rect(Rect2(0.0, 0.0, WORLD_W, WORLD_H), base_col)
	draw_rect(Rect2(256.0, 144.0, 528.0, 256.0), sun_col)
	draw_rect(Rect2(368.0, 224.0, 288.0, 240.0), sun_col)
	draw_rect(Rect2(0.0, 0.0, WORLD_W, 80.0), shade_col)
	draw_rect(Rect2(0.0, 560.0, WORLD_W, 80.0), shade_col)
	draw_rect(Rect2(0.0, 80.0, 96.0, 480.0), shade_col)
	draw_rect(Rect2(848.0, 80.0, 112.0, 480.0), shade_col)

	var step_size: int = 24 if _overgrown_mode else 32
	for gx: int in range(64, 880, step_size):
		for gy: int in range(112, 560, step_size):
			var h: int = posmod(gx * 5 + gy * 11, 7)
			if h > (4 if _overgrown_mode else 2):
				continue
			var tx: int = gx + (h * 4)
			var ty: int = gy + ((gx % 3) * 3)
			if tx >= 120 and tx <= 392 and ty >= 376 and ty <= 552:
				continue
			if tx >= 196 and tx <= 260 and ty <= 392:
				continue
			if tx >= 360 and tx <= 600 and ty >= 140 and ty <= 248:
				continue
			var tuft_col: Color = sun_col if h == 0 else shade_col
			if _sakura_mode and h == 2:
				draw_rect(Rect2(tx, ty, 2, 2), TREE_LIGHT_SAKURA)
			elif _overgrown_mode:
				draw_rect(Rect2(tx, ty - 2, 2, 4), shade_col)
				draw_rect(Rect2(tx + 2, ty - 3, 2, 5), base_col)
				draw_rect(Rect2(tx + 4, ty - 1, 1, 3), shade_col)
			else:
				draw_rect(Rect2(tx, ty, 2, 1), tuft_col)
				draw_rect(Rect2(tx + 2, ty - 1, 1, 2), tuft_col)


func _draw_dirt_paths() -> void:
	var fill_col: Color = PATH_OVERGROWN if _overgrown_mode else (PATH_SAKURA if _sakura_mode else PATH_DAY)
	var edge_col: Color = PATH_EDGE_OVERGROWN if _overgrown_mode else (PATH_EDGE_SAKURA if _sakura_mode else PATH_EDGE_DAY)

	var rects: Array[Rect2] = [
		Rect2(464.0, 240.0, 32.0, 128.0),
		Rect2(320.0, 336.0, 480.0, 32.0),
		Rect2(320.0, 352.0, 32.0, 32.0),
		Rect2(288.0, 162.0, 32.0, 190.0),
		Rect2(256.0, 162.0, 64.0, 32.0),
	]
	for r: Rect2 in rects:
		draw_rect(r.grow(2.0), edge_col)
	for r: Rect2 in rects:
		draw_rect(r, fill_col)
	draw_rect(Rect2(472.0, 272.0, 2.0, 2.0), edge_col)
	draw_rect(Rect2(486.0, 316.0, 2.0, 2.0), edge_col)
	draw_rect(Rect2(604.0, 346.0, 3.0, 2.0), edge_col)
	draw_rect(Rect2(698.0, 358.0, 2.0, 2.0), edge_col)
	draw_rect(Rect2(362.0, 350.0, 2.0, 2.0), edge_col)
	draw_rect(Rect2(298.0, 244.0, 2.0, 2.0), edge_col)
	if _overgrown_mode:
		draw_rect(Rect2(466.0, 294.0, 6.0, 4.0), GRASS_SHADE_OVERGROWN)
		draw_rect(Rect2(552.0, 338.0, 8.0, 4.0), GRASS_OVERGROWN)
		draw_rect(Rect2(378.0, 360.0, 6.0, 4.0), GRASS_SHADE_OVERGROWN)
		draw_rect(Rect2(290.0, 214.0, 6.0, 4.0), GRASS_OVERGROWN)

func _draw_water_channel_and_bridge() -> void:
	var lake_cols: Array[Color] = _current_lake_colors()
	var w_main: Color = lake_cols[0]
	var w_rim: Color = lake_cols[1]
	var w_deep: Color = lake_cols[2]

	# Water channel running north-south from top woods down into the Southwest Lake (x: 200..256).
	draw_rect(Rect2(200.0, 0.0, 56.0, 392.0), LAKE_BANK)
	draw_rect(Rect2(204.0, 0.0, 48.0, 392.0), w_rim)
	draw_rect(Rect2(208.0, 0.0, 40.0, 392.0), w_main)
	draw_rect(Rect2(216.0, 0.0, 24.0, 392.0), w_deep)

	# White Arched Admin Bridge spanning x: 188..288, y: 156..206 (walkway y: 162..194).
	draw_rect(Rect2(194.0, 198.0, 68.0, 10.0), Color(0.08, 0.14, 0.18, 0.35))
	# Stone side arch facade below south parapet.
	draw_rect(Rect2(192.0, 192.0, 72.0, 12.0), BRIDGE_SHADE)
	draw_rect(Rect2(202.0, 195.0, 20.0, 9.0), w_deep)
	draw_rect(Rect2(234.0, 195.0, 20.0, 9.0), w_deep)
	draw_rect(Rect2(206.0, 193.0, 12.0, 3.0), BRIDGE_ARCH)
	draw_rect(Rect2(238.0, 193.0, 12.0, 3.0), BRIDGE_ARCH)
	draw_rect(Rect2(226.0, 192.0, 4.0, 12.0), BRIDGE_WHITE)
	# Bridge deck & stone parapets.
	draw_rect(Rect2(188.0, 160.0, 100.0, 34.0), BRIDGE_SHADE)
	draw_rect(Rect2(188.0, 164.0, 100.0, 26.0), BRIDGE_WHITE)
	draw_rect(Rect2(188.0, 156.0, 100.0, 8.0), BRIDGE_WHITE)
	draw_rect(Rect2(188.0, 163.0, 100.0, 1.0), BRIDGE_ARCH)
	draw_rect(Rect2(188.0, 190.0, 100.0, 6.0), BRIDGE_WHITE)
	draw_rect(Rect2(188.0, 195.0, 100.0, 2.0), BRIDGE_ARCH)
	# Subtle bridge deck stone joints.
	for bx: int in range(200, 284, 16):
		draw_rect(Rect2(bx, 164, 1, 26), BRIDGE_SHADE)
		draw_rect(Rect2(bx - 1, 156, 3, 8), BRIDGE_SHADE)
		draw_rect(Rect2(bx - 1, 190, 3, 6), BRIDGE_SHADE)


func _draw_forest_lake_and_pier() -> void:
	var lake_cols: Array[Color] = _current_lake_colors()
	var w_main: Color = lake_cols[0]
	var w_rim: Color = lake_cols[1]
	var w_deep: Color = lake_cols[2]

	# Organic stepped 256x160 Forest Lake (x: 128..384, y: 384..544).
	draw_rect(Rect2(144.0, 384.0, 224.0, 160.0), LAKE_BANK)
	draw_rect(Rect2(128.0, 400.0, 256.0, 128.0), LAKE_BANK)
	draw_rect(Rect2(148.0, 388.0, 216.0, 152.0), w_rim)
	draw_rect(Rect2(132.0, 404.0, 248.0, 120.0), w_rim)
	draw_rect(Rect2(156.0, 394.0, 200.0, 140.0), w_main)
	draw_rect(Rect2(140.0, 410.0, 232.0, 108.0), w_main)
	draw_rect(Rect2(172.0, 414.0, 168.0, 100.0), w_deep)
	# Seamless join with northwest water channel.
	draw_rect(Rect2(204.0, 384.0, 48.0, 14.0), w_rim)
	draw_rect(Rect2(208.0, 384.0, 40.0, 18.0), w_main)
	# Tiny lily pads in SW corner.
	draw_rect(Rect2(160.0, 486.0, 8.0, 6.0), Color("#3D7A47"))
	draw_rect(Rect2(172.0, 496.0, 6.0, 4.0), Color("#5C8A47"))
	draw_rect(Rect2(162.0, 487.0, 2.0, 2.0), TREE_LIGHT_SAKURA if _sakura_mode else Color("#8BC97E"))

	# 32x48 Wooden Pier (x: 320..352, y: 376..424).
	draw_rect(Rect2(322.0, 424.0, 4.0, 8.0), PIER_DARK)
	draw_rect(Rect2(346.0, 424.0, 4.0, 8.0), PIER_DARK)
	draw_rect(Rect2(320.0, 376.0, 32.0, 48.0), PIER_DARK)
	for py: int in range(377, 423, 5):
		draw_rect(Rect2(321, py, 30, 4), PIER_WOOD)
	# Pier corner posts & small wooden stool.
	draw_rect(Rect2(320.0, 374.0, 4.0, 6.0), PIER_DARK)
	draw_rect(Rect2(348.0, 374.0, 4.0, 6.0), PIER_DARK)
	draw_rect(Rect2(320.0, 418.0, 4.0, 6.0), PIER_DARK)
	draw_rect(Rect2(348.0, 418.0, 4.0, 6.0), PIER_DARK)
	draw_rect(Rect2(338.0, 398.0, 8.0, 6.0), Color("#9E7450"))
	draw_rect(Rect2(338.0, 404.0, 8.0, 2.0), PIER_DARK)


# --- Y-Sorted Canon Landmarks ---

func _draw_boarding_house() -> void:
	# 224x144 px Small Vine Boarding House centered horizontally, base at y=0 (x: -112..112, y: -144..0).
	var win_col: Color = _current_window_color()
	var win_hi: Color = WINDOW_GLOW_HI if _window_glow > 0.35 else GLASS_MINT_HI

	# Ground contact shadow.
	house_canvas.draw_rect(Rect2(-114.0, -4.0, 228.0, 8.0), Color(0.08, 0.14, 0.10, 0.36))

	# Rust-red pitched main roof (y: -144..-80).
	house_canvas.draw_rect(Rect2(-116.0, -90.0, 232.0, 10.0), ROOF_RED_DARK)
	house_canvas.draw_rect(Rect2(-112.0, -126.0, 224.0, 36.0), ROOF_RED)
	house_canvas.draw_rect(Rect2(-104.0, -138.0, 208.0, 12.0), ROOF_RED_HI)
	house_canvas.draw_rect(Rect2(-96.0, -144.0, 192.0, 6.0), ROOF_RED_DARK)
	for ry: int in range(-120, -90, 8):
		house_canvas.draw_rect(Rect2(-112.0, float(ry), 224.0, 2.0), ROOF_RED_DARK)

	# Left & Right pointed gable dormers (x = -72 and x = +72).
	var dormer_xs: Array[int] = [-72, 72]
	for dx: int in dormer_xs:
		var gable_roof: PackedVector2Array = PackedVector2Array([
			Vector2(dx - 24, -104), Vector2(dx, -134), Vector2(dx + 24, -104)
		])
		var gable_wall: PackedVector2Array = PackedVector2Array([
			Vector2(dx - 18, -102), Vector2(dx, -126), Vector2(dx + 18, -102)
		])
		house_canvas.draw_colored_polygon(gable_roof, ROOF_RED_DARK)
		house_canvas.draw_colored_polygon(gable_wall, HOUSE_WHITE)
		_draw_grid_window(house_canvas, dx - 9, -110, 18, 16, win_col, win_hi)

	# Off-white horizontal-siding walls (x: -112..112, y: -80..0) + taupe stone base.
	house_canvas.draw_rect(Rect2(-112.0, -80.0, 224.0, 66.0), HOUSE_WHITE)
	for sy: int in range(-76, -16, 6):
		house_canvas.draw_rect(Rect2(-112.0, float(sy), 224.0, 1.0), HOUSE_SIDING)
	house_canvas.draw_rect(Rect2(-112.0, -14.0, 224.0, 14.0), HOUSE_BASE)
	house_canvas.draw_rect(Rect2(-112.0, -14.0, 224.0, 2.0), HOUSE_BASE_DARK)
	for bx: int in range(-104, 108, 16):
		house_canvas.draw_rect(Rect2(float(bx), -12.0, 1.0, 12.0), HOUSE_BASE_DARK)

	# White corner pilasters & eaves trim.
	house_canvas.draw_rect(Rect2(-112.0, -80.0, 6.0, 66.0), HOUSE_SIDING)
	house_canvas.draw_rect(Rect2(106.0, -80.0, 6.0, 66.0), HOUSE_SIDING)
	house_canvas.draw_rect(Rect2(-114.0, -80.0, 228.0, 4.0), HOUSE_SIDING)

	# Tall white grid-paned mansion windows.
	var win_xs: Array[int] = [-94, -56, 38, 76]
	for wx: int in win_xs:
		_draw_grid_window(house_canvas, wx, -66, 18, 38, win_col, win_hi)

	# Thick dark-green pixel ivy/vines climbing left wing & lower-right wall.
	var left_vines: Array[Rect2] = [
		Rect2(-112.0, -84.0, 14.0, 18.0), Rect2(-106.0, -68.0, 16.0, 22.0),
		Rect2(-112.0, -50.0, 12.0, 28.0), Rect2(-98.0, -40.0, 10.0, 18.0),
		Rect2(-108.0, -24.0, 18.0, 24.0), Rect2(-88.0, -20.0, 14.0, 16.0),
		Rect2(-96.0, -86.0, 20.0, 10.0), Rect2(-110.0, -104.0, 10.0, 22.0),
	]
	for vr: Rect2 in left_vines:
		house_canvas.draw_rect(vr, VINE_DARK)
		house_canvas.draw_rect(Rect2(vr.position.x + 2.0, vr.position.y + 2.0, maxf(vr.size.x - 6.0, 2.0), maxf(vr.size.y - 6.0, 2.0)), VINE_LIGHT)

	var right_vines: Array[Rect2] = [
		Rect2(92.0, -28.0, 20.0, 28.0), Rect2(78.0, -16.0, 18.0, 16.0),
		Rect2(98.0, -48.0, 14.0, 24.0), Rect2(102.0, -64.0, 10.0, 18.0),
	]
	for vr: Rect2 in right_vines:
		house_canvas.draw_rect(vr, VINE_DARK)
		house_canvas.draw_rect(Rect2(vr.position.x + 2.0, vr.position.y + 2.0, maxf(vr.size.x - 6.0, 2.0), maxf(vr.size.y - 6.0, 2.0)), VINE_LIGHT)


func _draw_boarding_portico() -> void:
	# Central white portico jutting 1 tile forward (x: -28..28, base at y=0).
	var win_col: Color = _current_window_color()
	var win_hi: Color = WINDOW_GLOW_HI if _window_glow > 0.35 else GLASS_MINT_HI

	portico_canvas.draw_rect(Rect2(-30.0, -2.0, 60.0, 6.0), Color(0.08, 0.14, 0.10, 0.34))
	# White portico frame & taupe plinth steps.
	portico_canvas.draw_rect(Rect2(-28.0, -66.0, 56.0, 52.0), HOUSE_WHITE)
	portico_canvas.draw_rect(Rect2(-28.0, -14.0, 56.0, 14.0), HOUSE_BASE)
	portico_canvas.draw_rect(Rect2(-24.0, -8.0, 48.0, 8.0), HOUSE_SIDING)
	portico_canvas.draw_rect(Rect2(-20.0, -4.0, 40.0, 4.0), HOUSE_WHITE)
	# Twin white porch columns.
	portico_canvas.draw_rect(Rect2(-26.0, -62.0, 6.0, 50.0), HOUSE_SIDING)
	portico_canvas.draw_rect(Rect2(20.0, -62.0, 6.0, 50.0), HOUSE_SIDING)
	# Front entrance arched glass door.
	portico_canvas.draw_rect(Rect2(-12.0, -48.0, 24.0, 36.0), Color("#6E4B32"))
	portico_canvas.draw_rect(Rect2(-10.0, -46.0, 20.0, 34.0), Color("#523622"))
	portico_canvas.draw_rect(Rect2(-7.0, -42.0, 5.0, 14.0), win_col)
	portico_canvas.draw_rect(Rect2(2.0, -42.0, 5.0, 14.0), win_col)
	portico_canvas.draw_rect(Rect2(-3.0, -24.0, 2.0, 2.0), WINDOW_GLOW)
	portico_canvas.draw_rect(Rect2(1.0, -24.0, 2.0, 2.0), WINDOW_GLOW)

	# Curved glass balcony above entrance.
	portico_canvas.draw_rect(Rect2(-24.0, -96.0, 48.0, 30.0), HOUSE_WHITE)
	portico_canvas.draw_rect(Rect2(-20.0, -94.0, 40.0, 24.0), win_col if _window_glow > 0.25 else GLASS_MINT)
	portico_canvas.draw_rect(Rect2(-18.0, -92.0, 10.0, 18.0), win_hi)
	portico_canvas.draw_rect(Rect2(-8.0, -94.0, 2.0, 24.0), HOUSE_WHITE)
	portico_canvas.draw_rect(Rect2(6.0, -94.0, 2.0, 24.0), HOUSE_WHITE)
	portico_canvas.draw_rect(Rect2(-20.0, -82.0, 40.0, 2.0), HOUSE_WHITE)
	# Balcony white balustrade rail.
	portico_canvas.draw_rect(Rect2(-26.0, -68.0, 52.0, 4.0), HOUSE_WHITE)
	for rx: int in range(-22, 23, 6):
		portico_canvas.draw_rect(Rect2(float(rx), -76.0, 2.0, 8.0), HOUSE_SIDING)
	portico_canvas.draw_rect(Rect2(-26.0, -78.0, 52.0, 2.0), HOUSE_WHITE)

	# Rust-red cupola dome capping the portico.
	portico_canvas.draw_rect(Rect2(-28.0, -100.0, 56.0, 6.0), ROOF_RED_DARK)
	portico_canvas.draw_rect(Rect2(-24.0, -110.0, 48.0, 10.0), ROOF_RED)
	portico_canvas.draw_rect(Rect2(-18.0, -118.0, 36.0, 8.0), ROOF_RED_HI)
	portico_canvas.draw_rect(Rect2(-10.0, -124.0, 20.0, 6.0), ROOF_RED_DARK)
	portico_canvas.draw_rect(Rect2(-2.0, -130.0, 4.0, 6.0), HOUSE_SIDING)


func _draw_grid_window(canvas: Node2D, x: int, y: int, w: int, h: int, pane_col: Color, hi_col: Color) -> void:
	canvas.draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color.WHITE)
	canvas.draw_rect(Rect2(x, y, w, h), pane_col)
	canvas.draw_rect(Rect2(x + 1, y + 1, 4, maxi(int(h * 0.4), 4)), hi_col)
	canvas.draw_rect(Rect2(x + floori(float(w) / 2.0) - 1, y, 2, h), Color.WHITE)
	canvas.draw_rect(Rect2(x, y + floori(float(h) * 0.35), w, 2), Color.WHITE)
	if h > 24:
		canvas.draw_rect(Rect2(x, y + floori(float(h) * 0.7), w, 2), Color.WHITE)


func _draw_greenhouse() -> void:
	# 80x80 Circular Glass Greenhouse rotunda flanked by two slim grey supply tanks + curved pipes.
	var glass_col: Color = GLASS_MINT.lerp(WINDOW_GLOW, smoothstep(0.22, 0.58, _window_glow))
	var glass_hi: Color = WINDOW_GLOW_HI if _window_glow > 0.38 else GLASS_MINT_HI

	greenhouse_canvas.draw_rect(Rect2(-50.0, -4.0, 100.0, 8.0), Color(0.08, 0.14, 0.10, 0.36))

	# Slim grey vertical supply tanks + curved side pipes.
	for side: int in [-1, 1]:
		var tx: float = -52.0 if side < 0 else 42.0
		var pipe_x: float = -42.0 if side < 0 else 36.0
		greenhouse_canvas.draw_rect(Rect2(tx, -46.0, 10.0, 44.0), TANK_DARK)
		greenhouse_canvas.draw_rect(Rect2(tx + 1.0, -44.0, 6.0, 40.0), TANK_GREY)
		greenhouse_canvas.draw_rect(Rect2(tx + 1.0, -48.0, 8.0, 3.0), TANK_GREY)
		greenhouse_canvas.draw_rect(Rect2(tx, -30.0, 10.0, 2.0), GLASS_MULLION)
		greenhouse_canvas.draw_rect(Rect2(pipe_x, -38.0, 6.0, 3.0), TANK_DARK)
		greenhouse_canvas.draw_rect(Rect2(pipe_x, -22.0, 6.0, 3.0), TANK_DARK)

	# Cylindrical stone plinth & translucent mint-teal glass walls.
	greenhouse_canvas.draw_rect(Rect2(-40.0, -10.0, 80.0, 10.0), HOUSE_BASE)
	greenhouse_canvas.draw_rect(Rect2(-38.0, -46.0, 76.0, 36.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-36.0, -44.0, 72.0, 32.0), glass_col)
	greenhouse_canvas.draw_rect(Rect2(-32.0, -42.0, 12.0, 26.0), glass_hi)

	# Plant silhouettes visible inside the glass.
	greenhouse_canvas.draw_rect(Rect2(-26.0, -24.0, 10.0, 12.0), VINE_DARK)
	greenhouse_canvas.draw_rect(Rect2(-22.0, -30.0, 6.0, 8.0), VINE_LIGHT)
	greenhouse_canvas.draw_rect(Rect2(14.0, -26.0, 12.0, 14.0), VINE_DARK)
	greenhouse_canvas.draw_rect(Rect2(16.0, -34.0, 8.0, 10.0), VINE_LIGHT)

	# Arched metal mullions & center glass entrance door.
	for mx: int in range(-28, 29, 14):
		greenhouse_canvas.draw_rect(Rect2(float(mx), -46.0, 2.0, 36.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-36.0, -30.0, 72.0, 2.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-8.0, -26.0, 16.0, 24.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-6.0, -24.0, 12.0, 20.0), glass_hi)

	# Domed glass rotunda roof (y: -80..-46).
	greenhouse_canvas.draw_rect(Rect2(-40.0, -48.0, 80.0, 4.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-34.0, -60.0, 68.0, 12.0), glass_col)
	greenhouse_canvas.draw_rect(Rect2(-26.0, -70.0, 52.0, 10.0), glass_col)
	greenhouse_canvas.draw_rect(Rect2(-14.0, -78.0, 28.0, 8.0), glass_hi)
	greenhouse_canvas.draw_rect(Rect2(-4.0, -82.0, 8.0, 4.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-2.0, -78.0, 4.0, 30.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(-20.0, -66.0, 2.0, 18.0), GLASS_MULLION)
	greenhouse_canvas.draw_rect(Rect2(18.0, -66.0, 2.0, 18.0), GLASS_MULLION)


func _draw_admin_terminal() -> void:
	# Vine-draped rectangular glass terminal topped with circular glass dome (base at y=0, x: -46..46).
	var glass_col: Color = GLASS_MINT.lerp(WINDOW_GLOW, smoothstep(0.22, 0.58, _window_glow))
	var glass_hi: Color = WINDOW_GLOW_HI if _window_glow > 0.38 else GLASS_MINT_HI

	terminal_canvas.draw_rect(Rect2(-48.0, -2.0, 96.0, 6.0), Color(0.08, 0.14, 0.10, 0.36))
	# White stone base & frame.
	terminal_canvas.draw_rect(Rect2(-46.0, -56.0, 92.0, 56.0), HOUSE_WHITE)
	terminal_canvas.draw_rect(Rect2(-46.0, -10.0, 92.0, 10.0), HOUSE_BASE)
	# Glass hall facade.
	terminal_canvas.draw_rect(Rect2(-40.0, -50.0, 74.0, 40.0), GLASS_MULLION)
	terminal_canvas.draw_rect(Rect2(-38.0, -48.0, 70.0, 36.0), glass_col)
	terminal_canvas.draw_rect(Rect2(-36.0, -46.0, 14.0, 28.0), glass_hi)
	for mx: int in range(-22, 24, 15):
		terminal_canvas.draw_rect(Rect2(float(mx), -48.0, 2.0, 36.0), GLASS_MULLION)
	terminal_canvas.draw_rect(Rect2(-38.0, -30.0, 70.0, 2.0), GLASS_MULLION)
	# East doorway opening onto the White Arched Admin Bridge.
	terminal_canvas.draw_rect(Rect2(34.0, -36.0, 12.0, 32.0), Color("#1E242D"))
	terminal_canvas.draw_rect(Rect2(36.0, -34.0, 8.0, 28.0), Color("#2D3A46"))
	# Small circular glass dome topping the terminal.
	terminal_canvas.draw_rect(Rect2(-48.0, -60.0, 96.0, 5.0), HOUSE_SIDING)
	terminal_canvas.draw_rect(Rect2(-24.0, -72.0, 48.0, 12.0), glass_col)
	terminal_canvas.draw_rect(Rect2(-14.0, -80.0, 28.0, 8.0), glass_hi)
	terminal_canvas.draw_rect(Rect2(-2.0, -82.0, 4.0, 22.0), GLASS_MULLION)
	# Pixel ivy draped over the roof corners.
	terminal_canvas.draw_rect(Rect2(-46.0, -60.0, 14.0, 16.0), VINE_DARK)
	terminal_canvas.draw_rect(Rect2(-42.0, -56.0, 8.0, 10.0), VINE_LIGHT)
	terminal_canvas.draw_rect(Rect2(20.0, -60.0, 16.0, 12.0), VINE_DARK)
	terminal_canvas.draw_rect(Rect2(24.0, -58.0, 10.0, 6.0), VINE_LIGHT)


func _draw_tree_node(canopy: Node2D, variant: int) -> void:
	# Crisp 48x64 layered deciduous tree (origin at trunk base (0, 0), trunk 16x16).
	var cols: Array[Color] = _current_canopy_colors()
	var c_light: Color = cols[0]
	var c_dark: Color = cols[1]
	var w_shift: int = (variant - 1) * 2

	canopy.draw_rect(Rect2(-14.0, -2.0, 28.0, 6.0), Color(0.08, 0.14, 0.08, 0.34))
	# Trunk (16x16 footprint).
	canopy.draw_rect(Rect2(-7.0, -20.0, 14.0, 20.0), TRUNK_DARK)
	canopy.draw_rect(Rect2(-5.0, -20.0, 9.0, 19.0), TRUNK_MAIN)
	# Layered rounded pixel canopy (48x48 above trunk).
	canopy.draw_rect(Rect2(-24.0, -48.0, 48.0, 28.0), c_dark)
	canopy.draw_rect(Rect2(-20.0, -56.0, 40.0, 38.0), c_dark)
	canopy.draw_rect(Rect2(-12.0, -64.0, 24.0, 12.0), c_dark)
	# Sunlit upper clusters.
	canopy.draw_rect(Rect2(-20.0 + float(w_shift), -52.0, 34.0, 22.0), c_light)
	canopy.draw_rect(Rect2(-14.0, -62.0, 24.0, 14.0), c_light)
	canopy.draw_rect(Rect2(-22.0, -42.0, 10.0, 12.0), c_light)
	canopy.draw_rect(Rect2(6.0, -36.0, 10.0, 8.0), c_dark)


# --- Animated FX Layers ---

func _draw_water_fx() -> void:
	var lake_cols: Array[Color] = _current_lake_colors()
	var rip_a: Color = lake_cols[1]
	var rip_b: Color = Color(1.0, 0.94, 0.88, 0.55) if _sunset_shimmer > 0.35 else lake_cols[1].lightened(0.22)
	var r1_x: int = 160 + (_fx_step % 36)
	var r2_x: int = 264 - ((_fx_step + 11) % 34)
	var r3_x: int = 196 + ((_fx_step + 23) % 30)
	var ch_y: int = 64 + ((_fx_step * 2) % 80)
	water_fx.draw_rect(Rect2(r1_x, 424, 22, 1), rip_b)
	water_fx.draw_rect(Rect2(r1_x + 6, 426, 10, 1), rip_a)
	water_fx.draw_rect(Rect2(r2_x, 456, 26, 1), rip_a)
	water_fx.draw_rect(Rect2(r2_x + 8, 458, 12, 1), rip_b)
	water_fx.draw_rect(Rect2(r3_x, 502, 20, 1), rip_a)
	water_fx.draw_rect(Rect2(216, ch_y, 16, 1), rip_b)
	water_fx.draw_rect(Rect2(220, ch_y + 180, 14, 1), rip_a)


func _draw_fishing_fx() -> void:
	var bob_x: int = int(ACTIVE_BOBBER_POS.x)
	var base_y: int = int(ACTIVE_BOBBER_POS.y)

	if _fish_state == FishState.FISH_IDLE:
		if _fish_settling:
			fishing_fx.draw_line(Vector2(330, 398), Vector2(304, 386), PIER_DARK, 1.0, false)
			fishing_fx.draw_line(Vector2(304, 386), Vector2(288, 378), HOUSE_WHITE, 1.0, false)
		else:
			var idle_bob_y: int = base_y + (_fx_step % 2)
			fishing_fx.draw_line(Vector2(332, 410), Vector2(304, 404), PIER_DARK, 1.0, false)
			fishing_fx.draw_line(Vector2(304, 404), Vector2(288, 402), HOUSE_WHITE, 1.0, false)
			fishing_fx.draw_rect(Rect2(288, 402, 1, idle_bob_y - 402), Color(0.86, 0.96, 1.0, 0.6))
			fishing_fx.draw_rect(Rect2(287, idle_bob_y, 3, 2), Color("#D94A44"))
			fishing_fx.draw_rect(Rect2(287, idle_bob_y - 1, 3, 1), Color("#F2EFE6"))
		return

	if _fish_state == FishState.FISH_WAITING:
		var wait_bob_y: int = base_y + int(roundf(sin(_anim_time * 4.2)))
		fishing_fx.draw_line(Vector2(330, 398), Vector2(304, 392), PIER_DARK, 1.0, false)
		fishing_fx.draw_line(Vector2(304, 392), Vector2(286, 390), HOUSE_WHITE, 1.0, false)
		fishing_fx.draw_line(Vector2(286, 390), Vector2(bob_x, wait_bob_y - 1), Color(0.88, 0.96, 1.0, 0.72), 1.0, false)
		fishing_fx.draw_rect(Rect2(bob_x - 3, wait_bob_y + 2, 7, 1), LAKE_RIM_DAY)
		fishing_fx.draw_rect(Rect2(bob_x - 1, wait_bob_y, 3, 2), Color("#D94A44"))
		fishing_fx.draw_rect(Rect2(bob_x - 1, wait_bob_y - 1, 3, 1), Color("#F5F2E8"))
		return

	if _fish_state == FishState.FISH_BITE:
		var tug: int = int(_bite_elapsed * 22.0) % 2
		var plunge_y: int = base_y + 4 + tug
		fishing_fx.draw_line(Vector2(330, 398), Vector2(304, 394), PIER_DARK, 1.0, false)
		fishing_fx.draw_line(Vector2(304, 394), Vector2(285, 396), HOUSE_WHITE, 1.0, false)
		fishing_fx.draw_line(Vector2(285, 396), Vector2(bob_x, plunge_y), Color(0.95, 0.99, 1.0, 0.92), 1.0, false)
		for ring_idx: int in range(2):
			var phase: float = fmod(_bite_elapsed * 2.3 + float(ring_idx) * 0.5, 1.0)
			var rx: int = 4 + int(phase * 12.0)
			var ry: int = 2 + int(phase * 5.0)
			var ring_col: Color = Color(0.86, 0.97, 1.0, (1.0 - phase) * 0.88)
			fishing_fx.draw_rect(Rect2(bob_x - rx + 2, plunge_y - ry, (rx - 2) * 2 + 1, 1), ring_col)
			fishing_fx.draw_rect(Rect2(bob_x - rx + 2, plunge_y + ry, (rx - 2) * 2 + 1, 1), ring_col)
			fishing_fx.draw_rect(Rect2(bob_x - rx, plunge_y - ry + 1, 2, (ry - 1) * 2 + 1), ring_col)
			fishing_fx.draw_rect(Rect2(bob_x + rx - 1, plunge_y - ry + 1, 2, (ry - 1) * 2 + 1), ring_col)
		fishing_fx.draw_rect(Rect2(bob_x - 1, plunge_y, 3, 2), Color("#B83B36"))
		fishing_fx.draw_rect(Rect2(bob_x - 1, plunge_y - 1, 3, 1), Color("#FFFFFF"))


func _update_atmosphere() -> void:
	var p: float = day_progress
	var prev_mote: float = _mote_alpha
	var atmo_col: Color = _sample_atmosphere_color(p)
	if _overgrown_mode:
		atmo_col = atmo_col.lerp(ATMO_OVERGROWN, 0.65)
	if _recall_cool_tint > 0.0:
		var recall_weight: float = clampf(_recall_cool_tint, 0.0, 1.0) * 0.65 * (1.0 - smoothstep(0.36, 0.46, p))
		if recall_weight > 0.0:
			atmo_col = atmo_col.lerp(ATMO_RECALL_COOL, recall_weight)
	atmosphere_modulate.color = atmo_col
	if _overgrown_mode:
		_window_glow = 0.0
		_sunset_shimmer = 0.0
		_dusk_glint = 0.0
		_mote_alpha = 0.0
		if prev_mote > 0.01:
			motes_fx.queue_redraw()
		return
	_window_glow = smoothstep(0.40, 0.60, p) * (1.0 - smoothstep(0.88, 0.96, p))
	_sunset_shimmer = smoothstep(0.36, 0.48, p) * (1.0 - smoothstep(0.62, 0.72, p))
	_dusk_glint = smoothstep(0.64, 0.74, p) * (1.0 - smoothstep(0.88, 0.96, p))
	_mote_alpha = smoothstep(0.50, 0.66, p) * (1.0 - smoothstep(0.88, 0.95, p))
	if prev_mote > 0.01 and _mote_alpha <= 0.01:
		motes_fx.queue_redraw()


func _sample_atmosphere_color(p: float) -> Color:
	var base: Color = ATMO_MORNING
	if p < 0.30:
		base = ATMO_MORNING
	elif p < 0.46:
		base = ATMO_MORNING.lerp(ATMO_SUNSET, smoothstep(0.30, 0.46, p))
	elif p < 0.58:
		base = ATMO_SUNSET
	elif p < 0.70:
		base = ATMO_SUNSET.lerp(ATMO_DUSK, smoothstep(0.58, 0.70, p))
	elif p < 0.88:
		base = ATMO_DUSK
	elif p < 0.94:
		base = ATMO_DUSK.lerp(ATMO_DAWN, smoothstep(0.88, 0.94, p))
	else:
		base = ATMO_DAWN.lerp(ATMO_MORNING, smoothstep(0.94, 1.0, p))
	# Campaign sky shift as the Birdcage fractures and opens.
	var sky_stage: int = _narrative_stage()
	if sky_stage == 2:
		base = base.lerp(Color(0.96, 0.80, 0.86, 1.0), 0.12)
	elif sky_stage >= 3:
		base = base.lerp(Color(1.0, 0.90, 0.84, 1.0), 0.10)
	return base


func _draw_atmosphere_fx() -> void:
	if _campfire_lit:
		var fire_pulse: float = 0.88 + 0.12 * sin(_anim_time * 9.0)
		atmosphere_fx.draw_circle(CAMPFIRE_POS, 54.0 * fire_pulse, Color(1.0, 0.56, 0.20, 0.12))
		atmosphere_fx.draw_circle(CAMPFIRE_POS, 30.0 * fire_pulse, Color(1.0, 0.72, 0.30, 0.18))
	if _window_glow > 0.01:
		var halo_col: Color = Color(1.0, 0.82, 0.36, 0.16 * _window_glow)
		var spill_col: Color = Color(1.0, 0.80, 0.38, 0.18 * _window_glow)
		var win_xs: Array[int] = [386, 424, 518, 556]
		for wx: int in win_xs:
			atmosphere_fx.draw_rect(Rect2(wx - 4, 154, 26, 44), halo_col)
			atmosphere_fx.draw_rect(Rect2(wx - 2, 224, 22, 10), spill_col)
		# Portico balcony & front porch spill.
		atmosphere_fx.draw_rect(Rect2(456, 144, 48, 34), halo_col)
		atmosphere_fx.draw_rect(Rect2(460, 238, 40, 14), spill_col)
		# Greenhouse & Admin Terminal warm glass aura.
		atmosphere_fx.draw_rect(Rect2(742, 286, 84, 54), Color(1.0, 0.84, 0.40, 0.15 * _window_glow))
		atmosphere_fx.draw_rect(Rect2(102, 152, 82, 50), Color(1.0, 0.84, 0.40, 0.14 * _window_glow))

	if _sunset_shimmer > 0.01:
		var sun_a: Color = Color(1.0, 0.62, 0.28, 0.40 * _sunset_shimmer)
		var sun_b: Color = Color(1.0, 0.82, 0.46, 0.30 * _sunset_shimmer)
		var s_off: int = (_fx_step % 6) - 3
		atmosphere_fx.draw_rect(Rect2(194 + s_off, 426, 38, 2), sun_a)
		atmosphere_fx.draw_rect(Rect2(218 - s_off, 452, 32, 2), sun_b)
		atmosphere_fx.draw_rect(Rect2(184 + s_off, 482, 34, 1), sun_a)

	if _dusk_glint > 0.01:
		var moon_a: Color = Color(0.62, 0.84, 1.0, 0.34 * _dusk_glint)
		var moon_b: Color = Color(0.76, 0.92, 1.0, 0.24 * _dusk_glint)
		var m_off: int = (_fx_step % 8) - 4
		atmosphere_fx.draw_rect(Rect2(204 + m_off, 434, 18, 1), moon_a)
		atmosphere_fx.draw_rect(Rect2(240 - m_off, 466, 16, 1), moon_b)
		atmosphere_fx.draw_rect(Rect2(196 + m_off, 496, 18, 1), moon_a)


func _draw_motes_fx() -> void:
	if _mote_alpha <= 0.01:
		return
	for i: int in range(MOTE_ANCHORS.size()):
		var base: Vector2 = MOTE_ANCHORS[i]
		var fi: float = float(i)
		var mx: int = int(roundf(base.x + sin(_anim_time * (0.55 + fi * 0.07) + fi * 1.7) * 14.0))
		var my: int = int(roundf(base.y + cos(_anim_time * (0.42 + fi * 0.06) + fi * 2.3) * 8.0))
		var pulse: float = 0.45 + 0.55 * (0.5 + 0.5 * sin(_anim_time * (1.8 + fi * 0.25) + fi * 1.9))
		var halo: Color = Color(1.0, 0.72, 0.28, 0.22 * _mote_alpha * pulse)
		var core: Color = Color(1.0, 0.92, 0.58, 0.80 * _mote_alpha * pulse)
		motes_fx.draw_rect(Rect2(mx - 1, my - 1, 3, 3), halo)
		motes_fx.draw_rect(Rect2(mx, my, 1, 1), core)


func _draw_sakura_petals() -> void:
	if not _sakura_mode:
		return
	for i: int in range(28):
		var fi: float = float(i)
		var seed_x: float = fi * 97.0
		var seed_y: float = fi * 53.0
		var speed_x: float = 16.0 + float(i % 4) * 5.0
		var speed_y: float = 20.0 + float(i % 3) * 6.0
		var sway: float = sin(_anim_time * (1.4 + float(i % 3) * 0.4) + fi) * 10.0
		var px: int = int(roundf(fposmod(seed_x + _anim_time * speed_x + sway, 640.0)))
		var py: int = int(roundf(fposmod(seed_y + _anim_time * speed_y, 360.0)))
		var col: Color = TREE_LIGHT_SAKURA if i % 3 != 0 else TREE_DARK_SAKURA
		if i % 5 == 0:
			col = Color("#FFE0EB")
		sakura_petals_fx.draw_rect(Rect2(px, py, 2, 2), col)
func _on_study_session_finished(was_focus: bool) -> void:
	if was_focus:
		day_progress = 0.48
		GameState.day_progress = 0.48
		_update_atmosphere()
		_redraw_world_art()
		if _debrief_open:
			return
		var speaker: int = GameState.study_sessions % 3
		if speaker == 1:
			_show_npc_bubble("Xong phiên #%d rồi! Nghỉ tay chút đi, Darling." % GameState.study_sessions, 5.0, zero_two_npc.position)
		elif speaker == 2:
			_show_npc_bubble("Làm tốt lắm (#%d)! Uống miếng nước rồi hẵng học tiếp nhé." % GameState.study_sessions, 5.0, goro_npc.position)
		else:
			_show_npc_bubble("Hết phiên #%d rồi. Đứng dậy thư giãn 5 phút đi." % GameState.study_sessions, 5.0, ichigo_npc.position)
	else:
		day_progress = 0.12
		GameState.day_progress = 0.12
		_update_atmosphere()
		_redraw_world_art()
		if not _debrief_open:
			_show_npc_bubble("Hết giờ nghỉ rồi, quay lại tập trung thôi nào.", 4.0, zero_two_npc.position)


# --- Birdcage Geodesic Glass Dome ---

func _current_dome_palette() -> Array[Color]:
	if _overgrown_mode:
		return [
			Color("#A3B2AE"),
			Color("#5C6D6A"),
			Color("#839691"),
			Color("#B0BEBA"),
		]
	var rib_hi: Color = Color("#DDE6EC")
	var rib_mid: Color = Color("#8FA8B8")
	var glass_tint: Color = Color("#CFEAF2")
	var sheen_tint: Color = Color("#EBF7FC")
	if _sakura_mode:
		rib_hi = rib_hi.lerp(Color("#F7DFE8"), 0.85)
		rib_mid = rib_mid.lerp(Color("#A892A2"), 0.85)
		glass_tint = glass_tint.lerp(Color("#FFD0E2"), 0.85)
		sheen_tint = sheen_tint.lerp(Color("#FFE8F0"), 0.85)
	var sunset_mix: float = clampf(_sunset_shimmer, 0.0, 1.0)
	var dusk_mix: float = clampf(_dusk_glint, 0.0, 1.0)
	if sunset_mix > 0.01:
		rib_hi = rib_hi.lerp(Color("#FFE0A6"), sunset_mix)
		rib_mid = rib_mid.lerp(Color("#B88B68"), sunset_mix)
		glass_tint = glass_tint.lerp(Color("#FFBE76"), sunset_mix)
		sheen_tint = sheen_tint.lerp(Color("#FFE2B0"), sunset_mix)
	if dusk_mix > 0.01:
		rib_hi = rib_hi.lerp(Color("#C4D2EE"), dusk_mix)
		rib_mid = rib_mid.lerp(Color("#6F7FA6"), dusk_mix)
		glass_tint = glass_tint.lerp(Color("#8EA4D4"), dusk_mix)
		sheen_tint = sheen_tint.lerp(Color("#C9D8F4"), dusk_mix)
	var dome_stage: int = _narrative_stage()
	if dome_stage == 2:
		rib_hi = rib_hi.lerp(Color("#F0C8D4"), 0.26)
		glass_tint = glass_tint.lerp(Color("#D898B8"), 0.26)
		sheen_tint = sheen_tint.lerp(Color("#FFD2BC"), 0.24)
	elif dome_stage >= 3:
		rib_hi = rib_hi.lerp(Color("#FFE8D2"), 0.30)
		glass_tint = glass_tint.lerp(Color("#F6C2C8"), 0.28)
		sheen_tint = sheen_tint.lerp(Color("#FFF0DF"), 0.32)
	return [rib_hi, rib_mid, glass_tint, sheen_tint]


func _draw_dome_rim_back() -> void:
	var pal: Array[Color] = _current_dome_palette()
	var curb_dark: Color = Color("#2C3742") if not _overgrown_mode else Color("#232C2B")
	var curb_mid: Color = pal[1]
	var glass_base: Color = Color(pal[2].r, pal[2].g, pal[2].b, 0.10)

	# Outer recessed steel footing along the 960x640 perimeter behind trees.
	draw_rect(Rect2(0, 0, 960, 28), glass_base)
	draw_rect(Rect2(0, 618, 960, 22), glass_base)
	draw_rect(Rect2(0, 28, 22, 590), glass_base)
	draw_rect(Rect2(938, 28, 22, 590), glass_base)

	draw_rect(Rect2(0, 0, 960, 4), curb_dark)
	draw_rect(Rect2(0, 4, 960, 2), curb_mid)
	draw_rect(Rect2(0, 636, 960, 4), curb_dark)
	draw_rect(Rect2(0, 634, 960, 2), curb_mid)
	draw_rect(Rect2(0, 0, 4, 640), curb_dark)
	draw_rect(Rect2(4, 0, 2, 640), curb_mid)
	draw_rect(Rect2(956, 0, 4, 640), curb_dark)
	draw_rect(Rect2(954, 0, 2, 640), curb_mid)

	# Stepped 96px corner chamfers so the Birdcage reads curved at all 4 corners.
	var tl_poly: PackedVector2Array = PackedVector2Array([
		Vector2(0, 0), Vector2(96, 0), Vector2(64, 16), Vector2(32, 36), Vector2(16, 64), Vector2(0, 96),
	])
	var tr_poly: PackedVector2Array = PackedVector2Array([
		Vector2(960, 0), Vector2(864, 0), Vector2(896, 16), Vector2(928, 36), Vector2(944, 64), Vector2(960, 96),
	])
	var bl_poly: PackedVector2Array = PackedVector2Array([
		Vector2(0, 640), Vector2(96, 640), Vector2(64, 624), Vector2(32, 604), Vector2(16, 576), Vector2(0, 544),
	])
	var br_poly: PackedVector2Array = PackedVector2Array([
		Vector2(960, 640), Vector2(864, 640), Vector2(896, 624), Vector2(928, 604), Vector2(944, 576), Vector2(960, 544),
	])
	draw_colored_polygon(tl_poly, Color(curb_dark.r, curb_dark.g, curb_dark.b, 0.42))
	draw_colored_polygon(tr_poly, Color(curb_dark.r, curb_dark.g, curb_dark.b, 0.42))
	draw_colored_polygon(bl_poly, Color(curb_dark.r, curb_dark.g, curb_dark.b, 0.42))
	draw_colored_polygon(br_poly, Color(curb_dark.r, curb_dark.g, curb_dark.b, 0.42))


func _draw_dome_rim_fx() -> void:
	var pal: Array[Color] = _current_dome_palette()
	var rib_hi: Color = pal[0]
	var rib_mid: Color = pal[1]
	var glass_soft: Color = Color(pal[2].r, pal[2].g, pal[2].b, 0.11)
	var glass_faint: Color = Color(pal[2].r, pal[2].g, pal[2].b, 0.08)
	var glint: Color = Color(pal[3].r, pal[3].g, pal[3].b, 0.13)
	var rib_line: Color = Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.72)
	var hi_line: Color = Color(rib_hi.r, rib_hi.g, rib_hi.b, 0.85)

	# Translucent perimeter glass bands.
	dome_rim_fx.draw_rect(Rect2(0, 0, 960, 26), glass_soft)
	dome_rim_fx.draw_rect(Rect2(0, 620, 960, 20), glass_faint)
	dome_rim_fx.draw_rect(Rect2(0, 26, 20, 594), glass_faint)
	dome_rim_fx.draw_rect(Rect2(940, 26, 20, 594), glass_faint)

	# Subtle stepped glass sheen ticks along top/sides.
	for sx: int in range(64, 928, 128):
		dome_rim_fx.draw_colored_polygon(
			PackedVector2Array([
				Vector2(sx, 2), Vector2(sx + 32, 2), Vector2(sx + 16, 24), Vector2(sx - 16, 24),
			]),
			glint
		)

	# Inner ring beam framing the perimeter.
	dome_rim_fx.draw_rect(Rect2(96, 24, 768, 2), rib_line)
	dome_rim_fx.draw_rect(Rect2(96, 23, 768, 1), hi_line)
	dome_rim_fx.draw_rect(Rect2(96, 618, 768, 2), rib_line)
	dome_rim_fx.draw_rect(Rect2(96, 617, 768, 1), hi_line)
	dome_rim_fx.draw_rect(Rect2(20, 96, 2, 448), rib_line)
	dome_rim_fx.draw_rect(Rect2(19, 96, 1, 448), hi_line)
	dome_rim_fx.draw_rect(Rect2(938, 96, 2, 448), rib_line)
	dome_rim_fx.draw_rect(Rect2(940, 96, 1, 448), hi_line)

	# Corner stepped geodesic arcs (96x96).
	var corner_arcs: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(96, 24), Vector2(64, 34), Vector2(36, 62), Vector2(20, 96)]),
		PackedVector2Array([Vector2(864, 24), Vector2(896, 34), Vector2(924, 62), Vector2(940, 96)]),
		PackedVector2Array([Vector2(96, 618), Vector2(64, 608), Vector2(36, 580), Vector2(20, 544)]),
		PackedVector2Array([Vector2(864, 618), Vector2(896, 608), Vector2(924, 580), Vector2(940, 544)]),
	]
	for arc: PackedVector2Array in corner_arcs:
		dome_rim_fx.draw_polyline(arc, rib_line, 2.0)
		dome_rim_fx.draw_polyline(arc, hi_line, 1.0)

	# Cross-braced structural ribs every 64px along north/south.
	for rx: int in range(96, 865, 64):
		dome_rim_fx.draw_rect(Rect2(rx, 0, 2, 26), rib_line)
		dome_rim_fx.draw_rect(Rect2(rx, 0, 1, 26), hi_line)
		dome_rim_fx.draw_rect(Rect2(rx, 618, 2, 22), rib_line)
		dome_rim_fx.draw_rect(Rect2(rx, 618, 1, 22), hi_line)
		if rx < 864:
			dome_rim_fx.draw_line(Vector2(rx, 24), Vector2(rx + 32, 0), Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.36), 1.0)
			dome_rim_fx.draw_line(Vector2(rx + 32, 0), Vector2(rx + 64, 24), Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.36), 1.0)
			dome_rim_fx.draw_line(Vector2(rx, 618), Vector2(rx + 32, 640), Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.30), 1.0)

	# Cross-braced structural ribs every 64px along west/east.
	for ry: int in range(96, 545, 64):
		dome_rim_fx.draw_rect(Rect2(0, ry, 22, 2), rib_line)
		dome_rim_fx.draw_rect(Rect2(0, ry, 22, 1), hi_line)
		dome_rim_fx.draw_rect(Rect2(938, ry, 22, 2), rib_line)
		dome_rim_fx.draw_rect(Rect2(938, ry, 22, 1), hi_line)
		if ry < 544:
			dome_rim_fx.draw_line(Vector2(20, ry), Vector2(0, ry + 32), Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.30), 1.0)
			dome_rim_fx.draw_line(Vector2(940, ry), Vector2(960, ry + 32), Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.30), 1.0)

	# Corner radial struts.
	dome_rim_fx.draw_line(Vector2(0, 0), Vector2(64, 34), rib_line, 2.0)
	dome_rim_fx.draw_line(Vector2(960, 0), Vector2(896, 34), rib_line, 2.0)
	dome_rim_fx.draw_line(Vector2(0, 640), Vector2(64, 608), rib_line, 2.0)
	dome_rim_fx.draw_line(Vector2(960, 640), Vector2(896, 608), rib_line, 2.0)

	# 2 tiny north rim surveillance cameras.
	_draw_dome_camera(Vector2(272, 22), 1)
	_draw_dome_camera(Vector2(672, 22), -1)

	if _overgrown_mode:
		_draw_dome_overgrown_details()


func _draw_dome_camera(pos: Vector2, facing_x: int) -> void:
	var cx: int = int(roundf(pos.x))
	var cy: int = int(roundf(pos.y))
	var mount_col: Color = Color("#4B5762")
	var body_col: Color = Color("#252D35")
	var trim_col: Color = Color("#6A7782")
	# Vertical mounting bracket attached to north rim beam.
	dome_rim_fx.draw_rect(Rect2(cx - 1, cy - 5, 3, 6), mount_col)
	# Compact angled camera housing.
	dome_rim_fx.draw_rect(Rect2(cx - 5, cy, 10, 6), body_col)
	dome_rim_fx.draw_rect(Rect2(cx - 4, cy, 8, 1), trim_col)
	# Angled lens barrel facing inward.
	var lens_x: int = cx + (5 if facing_x > 0 else -7)
	dome_rim_fx.draw_rect(Rect2(lens_x, cy + 2, 2, 3), Color("#14191F"))
	# Status LED (dead dark in Overgrown mode or right cam after Stage 3 shatter, slow-blinking red otherwise).
	var led_x: int = cx + (1 if facing_x > 0 else -3)
	var cam_dead: bool = _overgrown_mode or (_narrative_stage() >= 3 and facing_x < 0)
	if cam_dead:
		dome_rim_fx.draw_rect(Rect2(led_x, cy + 2, 2, 2), Color("#20262C"))
	elif _cam_led_on:
		dome_rim_fx.draw_rect(Rect2(led_x - 1, cy + 1, 4, 4), Color(1.0, 0.23, 0.31, 0.22))
		dome_rim_fx.draw_rect(Rect2(led_x, cy + 2, 2, 2), Color("#FF3B4E"))
	else:
		dome_rim_fx.draw_rect(Rect2(led_x, cy + 2, 2, 2), Color("#4A1D24"))


func _draw_dome_overgrown_details() -> void:
	var crack_col: Color = Color(0.14, 0.19, 0.18, 0.58)
	var moss_dark: Color = Color("#2B4736")
	var moss_light: Color = Color("#466E45")

	# Branched 1px crack lines on 5 perimeter glass panes.
	var cracks: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(180, 2), Vector2(188, 10), Vector2(184, 18), Vector2(192, 23)]),
		PackedVector2Array([Vector2(442, 4), Vector2(452, 11), Vector2(464, 14), Vector2(470, 22)]),
		PackedVector2Array([Vector2(760, 2), Vector2(752, 12), Vector2(746, 20)]),
		PackedVector2Array([Vector2(3, 286), Vector2(11, 294), Vector2(16, 308)]),
		PackedVector2Array([Vector2(957, 412), Vector2(948, 422), Vector2(942, 430)]),
	]
	for crack: PackedVector2Array in cracks:
		dome_rim_fx.draw_polyline(crack, crack_col, 1.0)
	dome_rim_fx.draw_line(Vector2(188, 10), Vector2(196, 12), crack_col, 1.0)
	dome_rim_fx.draw_line(Vector2(452, 11), Vector2(448, 19), crack_col, 1.0)
	dome_rim_fx.draw_line(Vector2(752, 12), Vector2(762, 16), crack_col, 1.0)

	# Creeping dark moss and vines on 6 perimeter rim struts.
	var moss_pts: Array[Vector2] = [
		Vector2(158, 18), Vector2(352, 20), Vector2(544, 18),
		Vector2(800, 19), Vector2(14, 224), Vector2(942, 352),
	]
	for mp: Vector2 in moss_pts:
		var mx: int = int(roundf(mp.x))
		var my: int = int(roundf(mp.y))
		dome_rim_fx.draw_rect(Rect2(mx - 3, my - 2, 7, 5), moss_dark)
		dome_rim_fx.draw_rect(Rect2(mx - 2, my - 1, 4, 3), moss_light)
		dome_rim_fx.draw_rect(Rect2(mx + 1, my + 3, 2, 6), moss_dark)
		dome_rim_fx.draw_rect(Rect2(mx - 2, my + 3, 2, 4), moss_light)

	# Vine draped across the right north camera (672, 22).
	dome_rim_fx.draw_rect(Rect2(666, 17, 11, 3), moss_dark)
	dome_rim_fx.draw_rect(Rect2(668, 18, 6, 2), moss_light)
	dome_rim_fx.draw_rect(Rect2(666, 20, 2, 8), moss_dark)
	dome_rim_fx.draw_rect(Rect2(675, 20, 2, 10), moss_dark)
	dome_rim_fx.draw_rect(Rect2(674, 24, 2, 3), moss_light)


func _draw_dome_lattice_fx() -> void:
	var pal: Array[Color] = _current_dome_palette()
	var rib_hi: Color = pal[0]
	var rib_mid: Color = pal[1]
	var sheen: Color = pal[3]

	# Keep all overhead lattice opacity strictly ultra-subtle (0.05..0.11).
	var col_rib: Color = Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.08)
	var col_hi: Color = Color(rib_hi.r, rib_hi.g, rib_hi.b, 0.07)
	var col_chord: Color = Color(rib_mid.r, rib_mid.g, rib_mid.b, 0.06)
	var col_sheen_a: Color = Color(sheen.r, sheen.g, sheen.b, 0.05)
	var col_sheen_b: Color = Color(sheen.r, sheen.g, sheen.b, 0.07)

	# Faint triangular sky-sheen glints in upper-left and upper-right dome panels.
	dome_lattice_fx.draw_colored_polygon(
		PackedVector2Array([Vector2(40, 24), Vector2(224, 24), Vector2(116, 104)]),
		col_sheen_a
	)
	dome_lattice_fx.draw_colored_polygon(
		PackedVector2Array([Vector2(736, 24), Vector2(920, 24), Vector2(844, 104)]),
		col_sheen_b
	)

	# Sparse thin 1px diagonal geodesic ribs arching across the top band (y: 0..112).
	var top_ribs: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(160, 0), Vector2(92, 62), Vector2(20, 128)]),
		PackedVector2Array([Vector2(320, 0), Vector2(236, 56), Vector2(152, 112)]),
		PackedVector2Array([Vector2(480, 0), Vector2(396, 50), Vector2(324, 92)]),
		PackedVector2Array([Vector2(480, 0), Vector2(564, 50), Vector2(636, 92)]),
		PackedVector2Array([Vector2(640, 0), Vector2(724, 56), Vector2(808, 112)]),
		PackedVector2Array([Vector2(800, 0), Vector2(868, 62), Vector2(940, 128)]),
	]
	for rib: PackedVector2Array in top_ribs:
		dome_lattice_fx.draw_polyline(rib, col_rib, 1.0)
	dome_lattice_fx.draw_line(Vector2(161, 0), Vector2(21, 128), col_hi, 1.0)
	dome_lattice_fx.draw_line(Vector2(799, 0), Vector2(939, 128), col_hi, 1.0)

	# 2 thin stepped geodesic latitude chords keeping the central courtyard open.
	var chord_a: PackedVector2Array = PackedVector2Array([
		Vector2(20, 96), Vector2(212, 66), Vector2(480, 52), Vector2(748, 66), Vector2(940, 96),
	])
	var chord_b: PackedVector2Array = PackedVector2Array([
		Vector2(20, 138), Vector2(176, 108), Vector2(324, 92),
	])
	var chord_c: PackedVector2Array = PackedVector2Array([
		Vector2(636, 92), Vector2(784, 108), Vector2(940, 138),
	])
	dome_lattice_fx.draw_polyline(chord_a, col_chord, 1.0)
	dome_lattice_fx.draw_polyline(chord_b, col_chord, 1.0)
	dome_lattice_fx.draw_polyline(chord_c, col_chord, 1.0)

	# Faint bottom corner ribs so lower corners mirror the enclosed dome.
	dome_lattice_fx.draw_line(Vector2(20, 520), Vector2(144, 620), col_chord, 1.0)
	dome_lattice_fx.draw_line(Vector2(940, 520), Vector2(816, 620), col_chord, 1.0)
	dome_lattice_fx.draw_line(Vector2(20, 560), Vector2(92, 620), col_rib, 1.0)
	dome_lattice_fx.draw_line(Vector2(940, 560), Vector2(868, 620), col_rib, 1.0)

	# 2 subtle overhead pane crack lines when Overgrown mode is active.
	if _overgrown_mode:
		var crack_hi: Color = Color(rib_hi.r, rib_hi.g, rib_hi.b, 0.11)
		dome_lattice_fx.draw_polyline(
			PackedVector2Array([Vector2(268, 42), Vector2(282, 58), Vector2(276, 74), Vector2(290, 88)]),
			crack_hi,
			1.0
		)
		dome_lattice_fx.draw_polyline(
			PackedVector2Array([Vector2(688, 36), Vector2(674, 52), Vector2(680, 68)]),
			crack_hi,
			1.0
		)


# --- Sakura Dome Progression (Line2D Cracks & CPUParticles2D Petals) ---

func _configure_dome_progression() -> void:
	var stage: int = _narrative_stage()
	_last_dome_stage = stage
	for child: Node in dome_cracks_fx.get_children():
		child.queue_free()

	if stage >= 1:
		var hairline_col: Color = Color(0.86, 0.94, 1.0, 0.24)
		var deep_col: Color = Color(0.95, 0.92, 0.98, 0.44)
		var seam_col: Color = Color(0.16, 0.22, 0.30, 0.38)
		var hairline_paths: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(180, 12), Vector2(204, 38), Vector2(228, 56)]),
			PackedVector2Array([Vector2(360, 8), Vector2(344, 32), Vector2(358, 54)]),
			PackedVector2Array([Vector2(560, 10), Vector2(582, 30), Vector2(568, 52)]),
			PackedVector2Array([Vector2(742, 16), Vector2(724, 42), Vector2(702, 58)]),
			PackedVector2Array([Vector2(860, 26), Vector2(834, 52), Vector2(812, 70)]),
		]
		var col_use: Color = deep_col if stage >= 2 else hairline_col
		var width_use: float = 1.5 if stage >= 2 else 1.0
		for pts: PackedVector2Array in hairline_paths:
			_add_crack_line(pts, col_use, width_use)
			if stage >= 2:
				_add_crack_line(pts, seam_col, 1.0, Vector2(1.0, 1.0))

	if stage >= 2:
		var branch_paths: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(204, 38), Vector2(174, 58), Vector2(146, 86)]),
			PackedVector2Array([Vector2(344, 32), Vector2(312, 56), Vector2(288, 78), Vector2(276, 102)]),
			PackedVector2Array([Vector2(582, 30), Vector2(616, 54), Vector2(648, 84)]),
			PackedVector2Array([Vector2(724, 42), Vector2(758, 66), Vector2(786, 98)]),
			PackedVector2Array([Vector2(448, 6), Vector2(468, 42), Vector2(444, 72), Vector2(462, 100)]),
			PackedVector2Array([Vector2(102, 22), Vector2(118, 64), Vector2(92, 106)]),
		]
		for pts: PackedVector2Array in branch_paths:
			_add_crack_line(pts, Color(0.96, 0.90, 0.98, 0.46), 1.5)
			_add_crack_line(pts, Color(0.12, 0.16, 0.24, 0.40), 1.0, Vector2(1.0, 1.0))

	if stage >= 3:
		# Shattered open-sky breach rim lines flanking the 3 breaches.
		var breach_rims: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(176, 0), Vector2(160, 44), Vector2(206, 78), Vector2(268, 64), Vector2(292, 26), Vector2(268, 0)]),
			PackedVector2Array([Vector2(412, 0), Vector2(396, 48), Vector2(452, 92), Vector2(532, 80), Vector2(564, 38), Vector2(544, 0)]),
			PackedVector2Array([Vector2(692, 0), Vector2(678, 42), Vector2(728, 76), Vector2(796, 62), Vector2(812, 24), Vector2(788, 0)]),
			PackedVector2Array([Vector2(452, 92), Vector2(432, 128), Vector2(460, 152)]),
			PackedVector2Array([Vector2(532, 80), Vector2(566, 114), Vector2(598, 132)]),
		]
		for pts: PackedVector2Array in breach_rims:
			_add_crack_line(pts, Color(0.98, 0.95, 0.92, 0.62), 2.0)

	# Sakura petal CPUParticles2D tied to campaign_stage.
	var grad: Gradient = Gradient.new()
	if stage >= 3:
		grad.set_color(0, Color("#FFE4EE"))
		grad.add_point(0.55, Color("#FFB7CE"))
		grad.set_color(1, Color(0.92, 0.64, 0.76, 0.0))
	else:
		grad.set_color(0, Color("#FFD6E6"))
		grad.set_color(1, Color(0.95, 0.72, 0.82, 0.0))
	dome_sakura_particles.color_ramp = grad

	if stage <= 0:
		dome_sakura_particles.emitting = false
	elif stage == 1:
		dome_sakura_particles.amount = 10
		dome_sakura_particles.lifetime = 9.0
		dome_sakura_particles.direction = Vector2(0.45, 0.88)
		dome_sakura_particles.gravity = Vector2(4.0, 6.0)
		dome_sakura_particles.initial_velocity_min = 8.0
		dome_sakura_particles.initial_velocity_max = 16.0
		dome_sakura_particles.scale_amount_min = 1.0
		dome_sakura_particles.scale_amount_max = 2.0
		dome_sakura_particles.color = Color(1.0, 0.78, 0.87, 0.58)
		dome_sakura_particles.emitting = true
	elif stage == 2:
		dome_sakura_particles.amount = 20
		dome_sakura_particles.lifetime = 8.5
		dome_sakura_particles.direction = Vector2(0.55, 0.85)
		dome_sakura_particles.gravity = Vector2(6.0, 7.0)
		dome_sakura_particles.initial_velocity_min = 12.0
		dome_sakura_particles.initial_velocity_max = 22.0
		dome_sakura_particles.scale_amount_min = 1.2
		dome_sakura_particles.scale_amount_max = 2.2
		dome_sakura_particles.color = Color(1.0, 0.75, 0.85, 0.72)
		dome_sakura_particles.emitting = true
	else:
		dome_sakura_particles.amount = 38
		dome_sakura_particles.lifetime = 8.0
		dome_sakura_particles.direction = Vector2(0.65, 0.85)
		dome_sakura_particles.gravity = Vector2(8.0, 9.0)
		dome_sakura_particles.initial_velocity_min = 18.0
		dome_sakura_particles.initial_velocity_max = 32.0
		dome_sakura_particles.scale_amount_min = 1.5
		dome_sakura_particles.scale_amount_max = 2.5
		dome_sakura_particles.color = Color(1.0, 0.84, 0.90, 0.86)
		dome_sakura_particles.emitting = true

	dome_cracks_fx.queue_redraw()


func _add_crack_line(points: PackedVector2Array, col: Color, width_val: float, shift: Vector2 = Vector2.ZERO) -> void:
	var line: Line2D = Line2D.new()
	line.points = points
	line.position = shift
	line.width = width_val
	line.default_color = col
	line.joint_mode = Line2D.LINE_JOINT_SHARP
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_NONE
	dome_cracks_fx.add_child(line)


func _draw_dome_breaches() -> void:
	if _narrative_stage() < 3:
		return
	var sky_warm: Color = Color(0.76, 0.92, 1.0, 0.14) if _dusk_glint < 0.35 else Color(0.46, 0.56, 0.82, 0.16)
	var sky_hi: Color = Color(1.0, 0.90, 0.78, 0.12)
	var shard_col: Color = Color(0.88, 0.96, 1.0, 0.34)
	var breaches: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(176, 0), Vector2(160, 44), Vector2(206, 78), Vector2(268, 64), Vector2(292, 26), Vector2(268, 0)]),
		PackedVector2Array([Vector2(412, 0), Vector2(396, 48), Vector2(452, 92), Vector2(532, 80), Vector2(564, 38), Vector2(544, 0)]),
		PackedVector2Array([Vector2(692, 0), Vector2(678, 42), Vector2(728, 76), Vector2(796, 62), Vector2(812, 24), Vector2(788, 0)]),
	]
	for poly: PackedVector2Array in breaches:
		dome_cracks_fx.draw_colored_polygon(poly, sky_warm)
	dome_cracks_fx.draw_colored_polygon(
		PackedVector2Array([Vector2(436, 0), Vector2(428, 38), Vector2(492, 58), Vector2(538, 22), Vector2(520, 0)]),
		sky_hi
	)
	# Hanging shattered glass shard triangles along breach rims.
	dome_cracks_fx.draw_colored_polygon(PackedVector2Array([Vector2(176, 0), Vector2(194, 0), Vector2(182, 24)]), shard_col)
	dome_cracks_fx.draw_colored_polygon(PackedVector2Array([Vector2(412, 0), Vector2(432, 0), Vector2(422, 30)]), shard_col)
	dome_cracks_fx.draw_colored_polygon(PackedVector2Array([Vector2(544, 0), Vector2(524, 0), Vector2(534, 28)]), shard_col)
	dome_cracks_fx.draw_colored_polygon(PackedVector2Array([Vector2(692, 0), Vector2(710, 0), Vector2(698, 24)]), shard_col)


# --- Ep 16 Dusk/Night Campfire & Fish Roasting ---

func _setup_campfire_light_texture() -> void:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1.0, 0.90, 0.65, 1.0))
	grad.add_point(0.45, Color(1.0, 0.56, 0.22, 0.42))
	grad.set_color(1, Color(1.0, 0.40, 0.10, 0.0))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	campfire_light.texture = tex
	campfire_light.texture_scale = 1.6


func _is_campfire_time() -> bool:
	return day_progress >= 0.58 and day_progress < 0.90


func _apply_campfire_state(lit: bool, instant: bool) -> void:
	_campfire_lit = lit
	campfire_light.enabled = lit
	campfire_embers.emitting = lit

	var zt_dest: Vector2 = ZT_NIGHT_POS if lit else ZT_DAY_POS
	var goro_dest: Vector2 = GORO_NIGHT_POS if lit else GORO_DAY_POS
	var ichigo_dest: Vector2 = ICHIGO_NIGHT_POS if lit else ICHIGO_DAY_POS

	zero_two_npc.position = zt_dest
	npc_talk_trigger.position = zt_dest + Vector2(0.0, -2.0)
	goro_npc.position = goro_dest
	goro_talk_trigger.position = goro_dest + Vector2(0.0, -2.0)
	ichigo_npc.position = ichigo_dest
	ichigo_talk_trigger.position = ichigo_dest + Vector2(0.0, -2.0)

	if not instant:
		var spots: Array[Vector2] = [zt_dest, goro_dest, ichigo_dest]
		for spot: Vector2 in spots:
			if pilot.position.distance_to(spot) < 14.0:
				var push: Vector2 = (pilot.position - spot).normalized()
				if push.length() < 0.1:
					push = Vector2.DOWN
				pilot.position = spot + push * 16.0

	campfire_canvas.queue_redraw()
	atmosphere_fx.queue_redraw()
	_update_prompts()


func _draw_campfire() -> void:
	# Ground contact shadow & flanking log benches.
	campfire_canvas.draw_rect(Rect2(-14.0, -2.0, 28.0, 7.0), Color(0.04, 0.06, 0.05, 0.42))
	campfire_canvas.draw_rect(Rect2(-26.0, -5.0, 8.0, 10.0), PIER_DARK)
	campfire_canvas.draw_rect(Rect2(-25.0, -4.0, 6.0, 8.0), PIER_WOOD)
	campfire_canvas.draw_rect(Rect2(18.0, -5.0, 8.0, 10.0), PIER_DARK)
	campfire_canvas.draw_rect(Rect2(19.0, -4.0, 6.0, 8.0), PIER_WOOD)

	# Stone ring around pit.
	var stones: Array[Rect2] = [
		Rect2(-10.0, -6.0, 5.0, 4.0), Rect2(-4.0, -8.0, 5.0, 4.0), Rect2(3.0, -8.0, 5.0, 4.0),
		Rect2(7.0, -5.0, 5.0, 4.0), Rect2(6.0, 0.0, 5.0, 4.0), Rect2(-1.0, 1.0, 5.0, 4.0),
		Rect2(-8.0, 0.0, 5.0, 4.0), Rect2(-12.0, -3.0, 4.0, 4.0),
	]
	for sr: Rect2 in stones:
		campfire_canvas.draw_rect(sr, Color("#3B4048"))
		campfire_canvas.draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 1.0), Color("#626B78"))

	# Ash pit & crossed split firewood logs.
	campfire_canvas.draw_rect(Rect2(-7.0, -5.0, 14.0, 6.0), Color("#1A191C"))
	campfire_canvas.draw_rect(Rect2(-7.0, -3.0, 14.0, 3.0), Color("#573D27"))
	campfire_canvas.draw_rect(Rect2(-5.0, -5.0, 10.0, 2.0), Color("#7D5636"))
	if _campfire_lit:
		var flicker: int = _campfire_frame % 3
		var tall: int = 12 + (flicker * 2)
		# Glowing coal bed.
		campfire_canvas.draw_rect(Rect2(-5.0, -4.0, 10.0, 3.0), Color("#D94A22"))
		# Flickering outer orange, mid amber, and hot pale-yellow core flames.
		campfire_canvas.draw_rect(Rect2(-5.0, float(-tall + 2), 10.0, float(tall)), Color("#FF6E24"))
		campfire_canvas.draw_rect(Rect2(-4.0 + float(flicker - 1), float(-tall - 1), 7.0, 5.0), Color("#FF8A2B"))
		campfire_canvas.draw_rect(Rect2(-3.0, float(-tall + 5), 6.0, float(tall - 5)), Color("#FFBE3D"))
		campfire_canvas.draw_rect(Rect2(-2.0, -7.0, 4.0, 4.0), Color("#FFF3B0"))
	else:
		# Subtle cold ember speck hint during daytime.
		campfire_canvas.draw_rect(Rect2(-2.0, -3.0, 4.0, 1.0), Color("#38343B"))

	# Skewered golden fish roasting prop after pressing [E].
	if _roast_skewer_timer > 0.0:
		campfire_canvas.draw_line(Vector2(-10.0, -10.0), Vector2(10.0, -15.0), Color("#B8A48C"), 1.0)
		campfire_canvas.draw_rect(Rect2(-3.0, -15.0, 6.0, 3.0), Color("#E6A852"))
		campfire_canvas.draw_rect(Rect2(3.0, -16.0, 2.0, 4.0), Color("#C98338"))


func _interact_campfire() -> void:
	if GameState.roast_buff_active:
		_show_toast("Đã có buff Cá Nướng cho xuất kích kế (+25 HP · -18% Hồi lướt)")
		return
	if _catch_count <= 0:
		_show_toast("Chưa có cá — ra cầu gỗ câu cá trước rồi đem lại nướng nhé!")
		return
	_catch_count -= 1
	GameState.fish_caught = _catch_count
	GameState.catch_count = _catch_count
	GameState.roast_buff_active = true
	GameState.save_progress()
	_roast_skewer_timer = 12.0
	roast_sfx.pitch_scale = randf_range(1.38, 1.54)
	roast_sfx.play()
	campfire_canvas.queue_redraw()
	_show_toast("Đã nướng 1 cá! Xuất kích kế: +25 HP · -18% Hồi lướt (Còn %d cá)" % _catch_count)
	_show_npc_bubble("Thơm quá đấy, Darling! Ăn xong nhớ ra trận bình an nhé.", 3.2, zero_two_npc.position)


func _show_toast(msg: String, duration: float = 2.85) -> void:
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(maxf(duration - 0.45, 0.1))
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(toast_label.hide)
