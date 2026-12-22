--!strict
-- Private Domicile. RV sleep: go inside a parked '83 Willard Moocher, lie on its bed, pick a wake time, sleep, wake up.
-- Lives in scripts\ as private_domicile.luau; its pictures are in scripts\private_domicile\.
--
-- Ways in:  Y at the side door latch, "Go inside" (not when locked), or HOLD the exit button in the driver's seat while
--           stopped with no gas or brake (a tap gets out as usual).
-- Inside:   a tap of Y at the bed ("Sleep"), the table, the driver's seat ("Drive") or the door ("Go outside"). The coffee maker,
--           the apples and the sink are the game's own ("Pour coffee", "Apple", "Freshen up": hold Y).
--           The view inside starts in first person, or in third if set so (in the phone app, or "view_inside" in
--           scripts\.data\private_domicile.json: "first" or "third"); the game's own view button changes it. On foot, unseen floor replaces the RV's own room, whose low ceiling would bend a
--           standing Jason's knees.
-- No weapons in the back; they are there again in the driver's seat and outside.
-- After a night both have full stamina, normal recovery (not "Tired") for two days and a longer stamina bar for one.
-- In bed:   both change into underwear before lying down, and back into their own clothes once they are up.
-- Going in uses the game's own passenger entry, cut short; going out is the game's own exit from the passenger seat, through
-- the side door. The other protagonist follows through the same door, stands inside, sleeps and gets the rewards too when
-- right by the RV. Otherwise only the player does. Switching character works inside while nothing is going on.
-- The RV must stand about level: on a slope the script refuses and asks for a better spot. It is frozen while in use.

local Prompt = require("prompt_helpers")
local GameUI = require("game_ui")

-- ---------------------------------------------------------------- settings
-- Everything positional is an offset from the RV in metres: x right, y forward, z up.
local RV = {
    model = "0x071F190F26C024CC", -- vise-validate: model-hash (moocher)
    inside = { x = 1.35, y_min = -6.2, y_max = 3.6, z_min = 0.4, z_max = 2.2 },
    aisle = { 0.1, -0.7, 1.12 }, -- clear of the doorway, so the partner can come in behind
    by_bed = { -0.1, -3.2, 1.12 },
    doorway = { 0.5, -0.05, 1.12 }, -- where walking out starts
    outside = { 3.2, -0.1, -0.02 },
    partner_past_door = { 2.3, -0.2, -0.02 },
    partner_outside = { 2.5, -1.8, -0.02 },
    from_cab = { -0.25, 0.75, 1.12 }, -- where the walk from the driver's seat to the back starts
    stand = { 0.44, 1.1, 0.12 }, -- floor spot where the partner waits
    floor = 0.12,
    -- Getting into bed only lines up with the mattress edge at this depth: the window side. The partner takes the edge.
    bed = { 0.45, -5.1, 0.77 },
    bed_partner = { 0.45, -4.55, 0.77 },
}
-- Prompt spots and how close (metres, flat) the player must be. The game's own reach of about 0.6 m is too short for the bed,
-- and it hides a prompt when someone stands in between, so this script decides itself when to show one.
local ENERGY = "~BLIP_STYLE_PSI_STAMINA_BUFFED~ " -- the game's own energy icon, as in its "Sleep until" label
-- `facing` replaces FACING where spots lie close together.
local SPOTS: { [string]: { text: string, at: { number }, reach: number, facing: number? } } = {
    enter = { text = "Go inside", at = { 1.55, -0.36, 0.78 }, reach = 4.5 }, -- by the door latch
    out = { text = "Go outside", at = { 1.0, 0.0, 0.9 }, reach = 1.1 },
    seat = { text = "Drive", at = { -0.7, 2.3, 0.9 }, reach = 1.8 },
    bed = { text = ENERGY .. "Sleep", at = { 0.2, -4.9, 0.95 }, reach = 2.3 },
    coffee = { text = "", at = { 1.0, -2.25, 1.15 }, reach = 1.4, facing = 0.6 }, -- the game's own prompts, on Y held
    sink = { text = "", at = { 1.0, -1.35, 1.05 }, reach = 1.2, facing = 0.6 },
    apple = { text = "", at = { -0.42, -1.77, 0.95 }, reach = 1.4, facing = 0.6 },
    -- The benches either side of the apples: of these three, the one looked at most directly counts.
    sit2 = { text = "Sit down", at = { -0.55, -1.15, 0.8 }, reach = 1.4, facing = 0.6 }, -- numbers as in HANGOUTS
    sit3 = { text = "Sit down", at = { -0.55, -2.4, 0.8 }, reach = 1.4, facing = 0.6 },
}
-- Things the RV is fitted with, all models of the game's own, fixed to the RV: where, and turned how far left.
-- The coffee maker, the apples and the sink are things the game itself knows how to use: it shows its own prompt at them
-- ("Pour coffee", "Apple", "Freshen up": hold Y), plays its own moves, puts the mug or the apple in the hand (with its own
-- Drink / Eat) and gives focus at the sink.
type Prop = { model: string, at: { number }, turn: number, room: boolean?, clear: boolean? }
local PROPS: { Prop } = {
    { model = "prop_am_coffee_filter_03a", at = { 1.12, -2.28, 0.9 }, turn = -math.pi / 2 },
    { model = "prop_am_cup_mug_leonida_01a", at = { 0.86, -1.9, 0.9 }, turn = 0.6 },
    { model = "prop_am_con_bowl_fruit_01a", at = { -0.42, -1.77, 0.89 }, turn = 0 }, -- by the aisle, clear of the seats
    -- The glass cupboard, top shelf to bottom (1.38, 1.155, 0.41).
    { model = "prop_am_coffee_beanmachine_pack_01a", at = { 0.88, -2.74, 1.38 }, turn = math.pi / 2 },
    { model = "prop_am_cup_mug_stack_01a", at = { 0.95, -2.97, 1.38 }, turn = math.pi / 2 },
    { model = "prop_am_eat_sandwich_sub_01a", at = { 0.86, -2.76, 1.185 }, turn = 0.4 },
    { model = "prop_am_cereal_cinnamonsurprise_box_01b", at = { 0.92, -2.78, 0.41 }, turn = math.pi / 2 },
    { model = "prop_am_snack_chips_phat_bag_01a", at = { 0.9, -3.03, 0.41 }, turn = math.pi / 2 },
    -- A small wall basin (its name is unknown) in the place of the RV's own sink. See-through and not hidden: hidden, the game
    -- shows no prompt at it.
    { model = "0x49BE6266D38328CE", at = { 1.255, -1.405, 0.08 }, turn = -math.pi / 2, clear = true },
    -- The room: the RV's low ceiling presses a standing player down (bent knees), so on foot inside they pass through the
    -- RV itself and get an unseen floor instead. ROOM keeps them off the furniture.
    -- The floor is a steel plate because it lies flat by itself: a tipped-over fence only sometimes holds anyone up.
    { model = "prop_am_steel_sheet_01a", at = { 0, -0.95, 0.07 }, turn = 0, room = true },
}
local PROP_TRIES = 4
-- Where to look for the things the game lets nobody use with the RV's body in between.
local THROUGH: { [string]: { number } } = { coffee = { 1.12, -2.28, 1.0 }, sink = { 0.95, -1.35, 0.9 } }
local MAKE_Z = -5.0
local ROOM_FRAMES = 6
-- Where someone can stand in there: { left, right, back, front } of each part.
local ROOM = {
    { -0.13, 0.44, -3.85, 1.6 }, -- the aisle
    { -0.62, 0.44, -0.65, 1.6 }, -- behind the front seats
    { 0.44, 0.9, -0.3, 0.05 }, -- at the door; further on there are cupboards at head height
}
-- How high the unseen floor lies. The game sets a standing player's feet on the RV's own floor and lets go of that when they
-- walk: Jason's view went up and down by 28 cm. So his feet are left alone (7 cm, as outside), and his floor lies where that
-- puts them on the RV's floor.
local FLOOR_HER, FLOOR_HIM = 0.07, 0.17
local TABLE_POSE = "sit_bench_attable"
local FACING = 0.3 -- cosine of the widest angle between where the player faces and the prompt
-- Each shot: camera position, what it looks at, field of view, how the camera drifts (metres over the whole shot), length.
local SHOTS = {
    -- Both bed menus share this one, from the aisle end of the foot: both faces, the partner in front. Drifts in once.
    menu = { from = { -0.3, -4.0, 1.6 }, at = { 0.9, -5.0, 0.95 }, fov = 48, drift = { 0.12, -0.08, -0.06 }, seconds = 14 },
    wake = { from = { 0.65, -4.5, 1.75 }, at = { 1.0, -5.05, 1.05 }, fov = 42, drift = { 0.03, 0.0, 0.03 }, seconds = 3.2 },
    -- Getting into and out of bed, along the bed from its foot: the floor of the aisle stays out of the frame, and with it
    -- the getting-in moves, made for a lower bed, that leave the feet in the air.
    climb = { from = { -0.55, -4.85, 1.55 }, at = { 0.85, -4.95, 0.9 }, fov = 55, drift = { 0.07, 0.0, -0.04 }, seconds = 9 },
    -- From up the aisle: the player getting up and standing, once the partner is out of bed.
    getup = { from = { 0.3, -2.2, 1.75 }, at = { 0.45, -4.6, 0.95 }, fov = 50, drift = { 0.0, 0.15, 0.0 }, seconds = 6 },
    -- Looking forward from the kitchen: changing between the cab and the back, and getting up to go out.
    -- At the table, one for each bench (by the number of the partner's spot there): across the table, and closer while eating.
    cab = { from = { 0.3, -2.5, 1.65 }, at = { -0.1, 1.6, 0.95 }, fov = 54, drift = { 0.0, 0.25, 0.0 }, seconds = 3 },
}
-- Falling asleep: one of these, picked at random.
local ASLEEP = {
    { from = { 0.4, -4.4, 1.95 }, at = { 0.7, -5.0, 0.8 }, fov = 55, drift = { 0.0, 0.0, -0.15 }, seconds = 3.0 },
    { from = { 1.15, -4.1, 1.5 }, at = { 0.6, -5.1, 0.95 }, fov = 50, drift = { -0.05, -0.05, -0.05 }, seconds = 3.0 },
    { from = { 0.3, -8.2, 1.5 }, at = { 0.4, -5.0, 0.95 }, fov = 32, drift = { 0.25, -0.5, 0.05 }, seconds = 3.0 },
    { from = { -0.3, -4.9, 1.35 }, at = { 0.9, -5.0, 0.95 }, fov = 45, drift = { 0.1, 0.0, -0.03 }, seconds = 3.0 },
}
-- Outside view of the side door while going in and out.
local DOOR_SHOT = { from = { 5.7, -3.5, 1.45 }, at = { 1.4, -0.1, 0.75 }, fov = 46, drift = { -1.2, 0.6, -0.15 }, seconds = 4 }
local WAKE = {
    { label = "07:00", minutes = 420, fraction = 0.25 },
    { label = "12:30", minutes = 750, fraction = 0.461 },
    { label = "18:00", minutes = 1080, fraction = 0.708 },
    { label = "00:01", minutes = 1, fraction = 0.986 },
}
local PHONE_POSE = "lying_cabanabed_left_cellphone" -- comes with real moves for getting into and out of bed (and a phone in hand)
local SLEEP_POSE = "lying_bench_sleep" -- on the back, eyes shut; gets up in a few seconds (the pillow sleep takes 7+)
local STAND_POSE = "stand_cellphone" -- plain standing is squashed by the low ceiling (bent knees); this pose is not
-- Where the partner spends the wait inside. `from`: the seat's spot in the aisle. Walking onto the benches fails (the
-- table's corner blocks the way; let through, people sink into the floor), so they wait there and sit down while the
-- player is not looking. Getting up the same way: the pose's own moves step back over the backrest. `low`: lower than this and they have sunk into the floor or the seat.
local HANGOUTS = {
    { at = RV.stand, pose = STAND_POSE, turn = math.pi, low = 0.8 }, -- facing back into the RV
    -- Benches (measured with rays): front seat y -1.1..-1.3 (backrest -1.0), table -1.5..-2.0, back seat -2.3..-2.5
    -- (backrest -2.6); seats 0.50 high, x -1.42 (wall) to -0.4. Posed 0.62 high: lower, the forearms sink into the table.
    { at = { -0.9, -1.18, 0.62 }, pose = "sit_bench_attable_cellphone", turn = math.pi, from = { -0.2, -1.2, 1.12 }, low = 0.3, also = { "sit_chair_attable_drink" } },
    { at = { -0.92, -2.42, 0.62 }, pose = "sit_bench_attable", turn = 0, from = { -0.2, -2.4, 1.12 }, low = 0.3, also = { "sit_chair_attable_eat_handheldfood", "sit_chair_attable_drink" } },
    -- Nowhere in the aisle: it is one person wide, and the way to the bed.
}
local STAY_SECONDS = { 20, 45 } -- how long the partner keeps to one spot
local AISLE_SECONDS = 4.0 -- how long they stay put anywhere else, before moving off to a spot
local SIT_WAIT_SECONDS = 5.0 -- waiting in the aisle by a seat for the player to look away; then they sit down anyway
-- The RV's own interior light (SET_VEHICLE_INTERIORLIGHT) shows nothing, so at night these are drawn every frame while
-- the RV is in use, each one just off one of the RV's own lamps (places measured on screenshots; the ceiling is at 1.83).
type Light = { at: { number }, range: number, power: number, colour: { number } }
local WARM = { 255, 200, 140 }
local SHADE = { 255, 140, 95 } -- through a red lampshade
local LIGHTS: { Light } = {
    -- The three square lamps on the ceiling: a small glow on each lamp, and its light in the room from lower down (all from
    -- the lamp itself, only the ceiling round it lights up). The bed has no lamp of its own.
    { at = { 0.06, 0.62, 1.74 }, range = 1.1, power = 0.9, colour = WARM },
    { at = { 0.06, 0.62, 1.4 }, range = 3.6, power = 3.0, colour = WARM },
    { at = { 0.06, -1.21, 1.74 }, range = 1.1, power = 0.9, colour = WARM },
    { at = { 0.06, -1.21, 1.4 }, range = 3.6, power = 3.0, colour = WARM },
    { at = { 0.06, -3.6, 1.74 }, range = 1.1, power = 0.9, colour = WARM },
    { at = { 0.1, -3.85, 1.4 }, range = 3.8, power = 3.2, colour = WARM },
    { at = { -1.15, 0.66, 1.44 }, range = 1.6, power = 0.8, colour = WARM }, -- strips under the left cupboards
    { at = { -1.15, -1.24, 1.44 }, range = 1.6, power = 0.8, colour = WARM },
    { at = { -1.3, -0.82, 1.4 }, range = 1.2, power = 0.4, colour = SHADE }, -- the two wall lamps
    { at = { -0.86, -2.6, 1.5 }, range = 1.2, power = 0.4, colour = SHADE },
}
local MAX_TILT = math.rad(6)
local HOLD_SECONDS = 0.5
-- What the player can set, in scripts\.data\private_domicile.json (read when the script loads; the phone app changes it too).
local Settings = { first = true }
do
    local saved = vise.storage.get("view_inside")
    if saved == nil then
        vise.storage.set("view_inside", "first")
    elseif string.find(string.lower(tostring(saved)), "^[t3]") ~= nil then
        Settings.first = false
    end
end
local WASH_SECONDS = 6.0
local WASH_PITCH = -1.0
local TAP_SECONDS = 0.35 -- Y let go sooner than this inside is a tap (Sleep, Drive)
local LAPSE_SECONDS = 6.0
local MENU_SECONDS = 180.0
local PARTNER_RANGE = 4.0 -- metres from the RV's sides
local FADE_ID = 0x52565331
local EXIT_BUTTONS = { "INPUT_VEH_EXIT", "INPUT_ENTER" }
local PEDALS = { "INPUT_VEH_ACCELERATE", "INPUT_VEH_BRAKE" }
local STILL_SECONDS = 0.5 -- how long to have been stopped without gas or brake before the hold counts
local PROMPT_INPUT = 4072372411 -- what the prompts listen to: Y / triangle on foot
local SWITCH_BUTTON = "INPUT_CHARACTER_WHEEL"
local FLAG_NO_CROUCH = 519
local DOOR_SECONDS = 12.0 -- longest wait for someone to get through the door
local BLOCKED = { "INPUT_MOVE_LR", "INPUT_MOVE_UD", "INPUT_JUMP", "INPUT_ENTER", "INPUT_ATTACK", "INPUT_AIM" }

local UNARMED = 0x5595784F -- empty hands

type Vec = { number }

local function log(text: string)
    vise.log("private_domicile: " .. text)
end

-- ---------------------------------------------------------------- game layer (every native call is in here)
local G = {}

local function N(name: string, signature: string, ...): ...any
    return vise.native.call(name, signature, ...)
end

-- For clean-up: one failing call must not stop the rest.
local function try(name: string, signature: string, ...): (boolean, any)
    local ok, result = pcall(vise.native.call, name, signature, ...)
    if not ok then
        log(name .. " failed: " .. tostring(result))
    end
    return ok, result
end

function G.player(): string
    return N("PLAYER::PLAYER_PED_ID", "->h")
end

function G.exists(entity: string?): boolean
    return entity ~= nil and vise.native.handle_valid(entity) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", entity) == true
end

function G.position(entity: string): (number, number, number)
    return N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", entity, true)
end

function G.world(rv: string, p: Vec): (number, number, number)
    return N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", rv, p[1], p[2], p[3])
end

function G.offset(rv: string, entity: string): (number, number, number)
    local x, y, z = G.position(entity)
    return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", rv, x, y, z)
end

function G.in_rv_seat(ped: string, rv: string): boolean
    return N("PED::IS_PED_IN_VEHICLE", "h,h,b,b,b->b", ped, rv, false, false, false) == true
end

function G.in_vehicle(ped: string): boolean
    return N("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", ped, false) == true
end

function G.find_rv(ped: string): string?
    local x, y, z = G.position(ped)
    local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, 10.0, set, 2)
    local found: string?, nearest = nil, math.huge -- another one may be driving past
    for i = 0, math.min(N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set), 40) - 1 do
        local item = N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
        local entity = N("MISC::_GET_ENTITY_FROM_ITEM", "i32->h", item)
        if vise.native.handle_valid(entity) and tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", entity)) == RV.model then
            local ex, ey, ez = G.position(entity)
            local far = (ex - x) ^ 2 + (ey - y) ^ 2 + (ez - z) ^ 2
            if far < nearest then
                found, nearest = entity, far
            end
        end
    end
    N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
    return found
end

function G.parked(rv: string): boolean
    return N("ENTITY::GET_ENTITY_SPEED", "h->f32", rv) < 0.1
end

-- Front-to-back and side-to-side tilt, in radians.
function G.tilt(rv: string): (number, number)
    local pitch, roll = N("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", rv, 2)
    return pitch, roll
end

function G.freeze(entity: string, on: boolean)
    N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, on)
end

function G.place(ped: string, rv: string, p: Vec, turn: number)
    local x, y, z = G.world(rv, p)
    N("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
    N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, x, y, z, false, false, false, 0.0)
    N("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, N("ENTITY::GET_ENTITY_HEADING", "h->f32", rv) + turn)
end

-- Puts the game camera behind the player. Only right some frames after the player was turned.
function G.camera_behind()
    try("CAMERA::_RESET_GAMEPLAY_CAM_HEADING_AND_PITCH", "->")
end

-- The game's own first-person view (the one the camera menu offers).
function G.first_person(): boolean
    local ok, on = pcall(vise.native.call, "CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE", "->b")
    return ok and on == true
end

function G.set_first_person(on: boolean)
    try("CAMERA::_SET_VIEW_MODE_FIRST_PERSON", "b->", on)
end

function G.phone_out(): boolean
    local ok, open = pcall(vise.gameui.phone.is_open)
    return ok and open == true
end

function G.press_phone()
    try("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, vise.joaat("INPUT_PHONE"), 1.0)
end

function G.wheel_held(): boolean
    return N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, vise.joaat("INPUT_CHARACTER_WHEEL")) == true
end

-- With `walk` the person gets there by themself, with the pose's own moves; otherwise they are put there at once.
function G.pose(ped: string, rv: string, p: Vec, pose: string, turn: number, collides: boolean?, walk: boolean?)
    local x, y, z = G.world(rv, p)
    local heading = N("ENTITY::GET_ENTITY_HEADING", "h->f32", rv) + turn
    if not collides then
        G.ghost(ped, rv)
    end
    N("TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,u32,f32,b->", ped, vise.anim.hash(pose),
        x, y, z, heading, -1, false, walk ~= true, 0, -1.0, false)
end

function G.lie(ped: string, rv: string, p: Vec, pose: string)
    G.pose(ped, rv, p, pose, math.pi / 2)
end

-- Lets someone pass through the RV's walls, until G.collide.
function G.ghost(ped: string, rv: string)
    N("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", ped, rv, false)
end

-- Walks someone in a straight line to a spot of the RV.
function G.go_to(ped: string, rv: string, p: Vec)
    local x, y, z = G.world(rv, p)
    local b = buffer.create(80)
    buffer.writef32(b, 0, x)
    buffer.writef32(b, 4, y)
    buffer.writef32(b, 8, z)
    buffer.writef32(b, 0x10, 1.0) -- walking speed
    buffer.writei32(b, 0x14, 8000)
    buffer.writeu8(b, 0x18, 1)
    buffer.writef32(b, 0x1C, 0.5)
    local words = {}
    for i = 0, 9 do
        words[i + 1] = string.format("0x%08X%08X", buffer.readu32(b, i * 8 + 4), buffer.readu32(b, i * 8))
    end
    N("TASK::TASK_GO_STRAIGHT_TO_COORD", "h,u64,u64,u64,u64,u64,u64,u64,u64,u64,u64->", ped, table.unpack(words))
end

-- Ends a pose with its own get-up animation.
function G.wake(ped: string)
    N("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
end

-- Lying, sitting or any other held pose.
function G.posed(ped: string): boolean
    -- Some sleeping poses do not count as lying down for the game.
    return N("PED::_IS_PED_LYING_DOWN", "h->b", ped) == true or N("PED::IS_PED_USING_ANY_SCENARIO", "h->b", ped) == true
end

-- Still at it: walking up to a pose, in it, or getting out of it.
function G.at_pose(ped: string): boolean
    return N("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped) == true
end

-- What is attached to someone and shows (a phone in the hand, say), to notice a prop appearing. Poses keep their props
-- attached but hidden until needed.
function G.props(ped: string): { [string]: boolean }
    local found = {}
    local x, y, z = G.position(ped)
    local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, 2.0, set, 3)
    for i = 0, math.min(N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set), 30) - 1 do
        local entity = N("MISC::_GET_ENTITY_FROM_ITEM", "i32->h", N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set))
        if vise.native.handle_valid(entity) and N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", entity, ped) == true
            and N("ENTITY::IS_ENTITY_VISIBLE", "h->b", entity) == true
        then
            found[tostring(entity)] = true
        end
    end
    N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
    return found
end

function G.new_prop(ped: string, before: { [string]: boolean }): boolean
    for entity in G.props(ped) do
        if not before[entity] then
            return true
        end
    end
    return false
end

-- Objects around a place this high in the RV: handle and model.
function G.objects(rv: string, height: number): { { entity: string, model: string } }
    local found = {}
    local x, y, z = G.world(rv, { 0, -2.2, height })
    local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, 3.5, set, 3)
    for i = 0, math.min(N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set), 60) - 1 do
        local entity = N("MISC::_GET_ENTITY_FROM_ITEM", "i32->h", N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set))
        if vise.native.handle_valid(entity) then
            table.insert(found, { entity = entity, model = tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", entity)) })
        end
    end
    N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
    return found
end

function G.attached(entity: string, rv: string): boolean
    return N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", entity, rv) == true
end

-- Fixed to something or someone.
function G.held(entity: string): boolean
    return N("ENTITY::IS_ENTITY_ATTACHED", "h->b", entity) == true
end

function G.attach(entity: string, rv: string, p: Vec, turn: number)
    N("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", entity, rv, 0, p[1], p[2], p[3], 0, 0, turn,
        false, false, false, false, 2)
end

-- Shifts someone a little, whatever they are doing. The first flag keeps that going (without it a held mug is gone).
function G.lift(ped: string, rv: string, p: Vec)
    local x, y, z = G.world(rv, p)
    N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, x, y, z, true, false, false, 0.0)
end

-- Whether the game fits this one's feet to the ground (0 off, 2 on).
function G.fit_feet(ped: string, on: boolean)
    try("PED::SET_PED_LEG_IK_MODE", "h,i32->", ped, if on then 2 else 0)
end

function G.male(ped: string): boolean
    return N("PED::IS_PED_MALE", "h->b", ped) == true
end

-- How far a spot is from the middle of the player's view, as an angle.
function G.off_view(rv: string, p: Vec): number
    local x, y, z = G.world(rv, p)
    local cx, cy, cz = N("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local pitch, _, yaw = N("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
    x, y, z = x - cx, y - cy, z - cz
    local ahead = -math.sin(yaw) * math.cos(pitch) * x + math.cos(yaw) * math.cos(pitch) * y + math.sin(pitch) * z
    return math.acos(math.clamp(ahead / math.max(0.01, math.sqrt(x * x + y * y + z * z)), -1, 1))
end

-- Which way the player looks, from the RV's nose: left (radians) and up.
function G.view(rv: string): (number, number)
    local pitch, _, yaw = N("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
    return yaw - N("ENTITY::GET_ENTITY_HEADING", "h->f32", rv), pitch
end

-- How far up the player looks (negative: down), and a push of the stick to look down.
function G.view_pitch(): number
    return (N("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2))
end

local LOOK_UD = vise.joaat("INPUT_LOOK_UD")
function G.look_down()
    try("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, LOOK_UD, 0.6)
end

-- Busy with one of the game's own things to eat, drink or handle.
function G.using_item(ped: string): boolean
    local ok, busy = pcall(vise.native.call, "TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h->b", ped)
    return ok and busy == true
end

-- For things only: it switches off the whole collision. People pass through the RV with G.ghost.
function G.untouchable(entity: string)
    try("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", entity, false, false, false)
end

-- The RV's own body. Only while the RV is held still: without it, it would sink into the ground.
function G.body(rv: string, on: boolean)
    N("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", rv, on, true, false)
end

function G.unseen(entity: string)
    try("ENTITY::SET_ENTITY_VISIBLE", "h,b,b->", entity, false, false)
end

function G.see_through(entity: string)
    try("ENTITY::SET_ENTITY_ALPHA", "h,i32,b,b->", entity, 0, false, false)
end

-- Lets go of a thing fixed to the (held) RV and makes it solid right where it is. Fixed things never hold anyone up.
function G.solid(entity: string, rv: string)
    N("ENTITY::DETACH_ENTITY", "h,b,b->", entity, false, false)
    N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
    N("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", entity, true, true, false)
    N("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", entity, rv, false)
end

-- A model by its name, or by its number where the name is unknown.
function G.model(name: string): string
    return if string.sub(name, 1, 2) == "0x" then name else tostring(vise.mm3_64(name))
end

-- Asks for an object that stays put. It turns up a moment later, at this place.
function G.make(rv: string, model: string, p: Vec)
    local x, y, z = G.world(rv, p)
    try("VISE::_CREATE_OBJECT", "u64,v3,b->i32", G.model(model), x, y, z, false)
end

function G.delete(entity: string)
    if G.exists(entity) then
        try("ENTITY::DETACH_ENTITY", "h,b,b->", entity, false, false)
        try("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(entity))
    end
end

function G.collide(ped: string)
    try("ENTITY::_REMOVE_ALL_NO_COLLISION_ENTITIES", "h->", ped)
end

function G.seat(ped: string, rv: string, seat: number)
    N("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, rv, seat)
end

function G.clear(ped: string)
    N("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
end

-- The game's own way to the passenger seat and back, through the side door.
function G.walk_in(ped: string, rv: string)
    N("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", ped, rv, math.floor(DOOR_SECONDS * 1000), 0, 1.0, 0)
end

-- The game's own walk to a seat; from inside it is the short way, with the real sitting-down moves.
function G.sit_down(ped: string, rv: string, seat: number)
    N("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", ped, rv, 5000, seat, 1.0, 0)
end

-- The game's own getting out. From the RV's front seats it walks back through the RV and out of the side door, opening
-- and closing it.
function G.leave(ped: string, rv: string)
    N("TASK::TASK_LEAVE_VEHICLE", "h,h,i32,h,u64,i32->", ped, rv, 0, string.rep("\0", 16), 0, 0)
end

function G.door_ajar(rv: string): boolean
    local ok, ratio = pcall(vise.native.call, "VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", rv, 2)
    return ok and type(ratio) == "number" and ratio > 0.05
end

function G.side_door(rv: string, open: boolean)
    if open then
        try("VEHICLE::SET_VEHICLE_DOOR_OPEN", "h,i32,b,b->", rv, 2, false, false)
    else
        try("VEHICLE::SET_VEHICLE_DOOR_SHUT", "h,i32,b->", rv, 2, false)
    end
end

function G.engine_off(rv: string)
    try("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", rv, false, true, false)
end

function G.pedals(): boolean
    for _, control in PEDALS do
        if N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, vise.joaat(control)) == true then
            return true
        end
    end
    return false
end

function G.stand_still(ped: string)
    N("TASK::TASK_STAND_STILL", "h,i32->", ped, -1)
end

function G.turn(rv: string, ped: string): number
    return N("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) - N("ENTITY::GET_ENTITY_HEADING", "h->f32", rv)
end

function G.locked(rv: string): boolean
    return N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", "h->i32", rv) > 1
end

-- Keeps tall people from crouching under the RV's ceiling.
function G.no_crouch(ped: string, on: boolean)
    try("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, FLAG_NO_CROUCH, on)
end

function G.block_switch()
    pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, vise.joaat(SWITCH_BUTTON), true)
end

-- A prompt on the RV that the game always shows (last argument), however far away or hidden the spot is.
function G.prompt(rv: string, p: Vec, text: string): number?
    local id = N("PLAYER::_REGISTER_STANDALONE_INTERACTION", "i32,v3,h,v3,b,b,i32,b->i32",
        Prompt.DEFINITION - 0x100000000, 0, 0, 0, rv, p[1], p[2], p[3], true, false, 0, true)
    if type(id) ~= "number" or id == 0 then
        return nil
    end
    local ok, why = Prompt.set_text(id, text)
    if not ok then
        log("prompt without words: " .. tostring(why))
    end
    N("PLAYER::_GRANT_INTERACTION", "i32->", id)
    return id
end

function G.prompt_off(id: number)
    if Prompt.exists(id) then
        try("PLAYER::_UNREGISTER_STANDALONE_INTERACTION", "i32->", id)
    end
end

function G.seat_free(rv: string, seat: number): boolean
    return not vise.native.handle_valid(N("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", rv, seat))
end

-- The other protagonist, when close enough to get in with the player (or already in one of the RV's seats).
-- The game keeps a valid but far away ped for a partner who is not around.
-- The other protagonist, when they are around.
function G.companion(): string?
    local ok, mate = pcall(vise.native.call, "PLAYER::_GET_PARTNER_PED", "->h")
    if not ok or not G.exists(mate) or mate == G.player()
        or N("ENTITY::IS_ENTITY_DEAD", "h,b->b", mate, false) == true then
        return nil
    end
    return mate
end

function G.partner(rv: string): string?
    local mate = G.companion()
    if mate == nil then
        return nil
    end
    if G.in_rv_seat(mate, rv) then
        return mate
    end
    local x, y, z = G.offset(rv, mate)
    local b = RV.inside
    local dx = math.max(math.abs(x) - b.x, 0)
    local dy = math.max(y - b.y_max, b.y_min - y, 0)
    if dx * dx + dy * dy > PARTNER_RANGE * PARTNER_RANGE or math.abs(z) > 3 or G.in_vehicle(mate) then
        return nil
    end
    return mate
end

function G.calm(ped: string): boolean
    return N("ENTITY::IS_ENTITY_DEAD", "h,b->b", ped, false) ~= true
        and N("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", N("PLAYER::PLAYER_ID", "->h")) == 0
end

function G.fade_out(ms: number)
    N("CAMERA::_INITIATE_SCREEN_FADE_OUT", "i32,i32,i32,i32,i32,b,i32,i32->", FADE_ID, ms, 0, 0, 0, false, 0, 0)
end

function G.fade_in(ms: number)
    try("CAMERA::_REVOKE_SCREEN_FADE_OUT", "u32,i32,i32->", FADE_ID, ms, 0x15)
end

function G.faded_out(): boolean
    return N("CAMERA::IS_SCREEN_FADED_OUT", "->b") == true
end

function G.faded_in(): boolean
    return N("CAMERA::IS_SCREEN_FADED_IN", "->b") == true
end

function G.night(): boolean
    local hour = N("CLOCK::GET_CLOCK_HOURS", "->i32")
    return hour >= 20 or hour < 6
end

function G.light(x: number, y: number, z: number, light: any)
    local c = light.colour
    N("GRAPHICS::DRAW_LIGHT_WITH_RANGE", "v3,i32,i32,i32,f32,f32->", x, y, z, c[1], c[2], c[3], light.range, light.power)
end

function G.minutes(): number
    return N("CLOCK::GET_CLOCK_HOURS", "->i32") * 60 + N("CLOCK::GET_CLOCK_MINUTES", "->i32")
end

function G.set_minutes(total: number, skip_event: boolean)
    local m = math.floor(total) % 1440
    N("CLOCK::SET_CLOCK_TIME", "i32,i32,i32,b->", m // 60, m % 60, 0, skip_event)
end

function G.advance_to(fraction: number)
    N("CLOCK::_SET_CLOCK_TIME_FROM_DAY_FRACTION", "f32,b->", fraction, true)
end

function G.pause_clock(on: boolean)
    try("CLOCK::PAUSE_CLOCK", "b->", on)
end

-- Stamina and health come back at normal speed. The game halves stamina for someone "Tired" (0.5).
function G.normal_recovery(ped: string)
    try("PED::_SET_STAMINA_RECHARGE_MULTIPLIER", "h,f32->", ped, 1.0)
    try("PED::_SET_HEALTH_RECHARGE_MULTIPLIER", "h,f32->", ped, 0.25)
end

-- True while the game slows this one's stamina down for being tired.
function G.tired(ped: string): boolean
    local ok, speed = try("PED::_GET_STAMINA_RECHARGE_MULTIPLIER", "h->f32", ped)
    return ok and type(speed) == "number" and speed > 0.4 and speed < 0.6
end

-- The longer stamina bar the game gives after sleep.
function G.stamina_boost(ped: string, on: boolean)
    try("PLAYER::_SET_PLAYER_STAMINA_BOOST_ACTIVE", "h,b,b->", ped, on, true)
end

-- Quiet: no tired look on the bars and no message about it while the night goes by.
function G.quiet(on: boolean)
    try("HUD::_SUPPRESS_HUD_METER_EFFECTS", "b->", on)
end

function G.drop_messages()
    for _, kind in { 4, 11 } do -- tips at the left, lines at the right
        try("HUD::_STOP_ALL_HUD_MESSAGES_OF_TYPE", "i32->", kind)
    end
end

-- The game's health and stamina bars come up for a moment.
function G.show_bars()
    try("HUD::_NOTIFY_HUD_METER_CHANGED", "i32->", 0)
    try("HUD::_NOTIFY_HUD_METER_CHANGED", "i32->", 1)
end

-- Seconds on the game's calendar.
function G.calendar(): number
    return N("CLOCK::_GET_SECONDS_SINCE_BASE_YEAR", "->i32")
end

-- No weapons for this one, as the game does it at its own bed; whatever is in the hand goes away.
function G.weapons(ped: string, on: boolean)
    if on then
        try("WEAPON::_ENABLE_WEAPON_SELECTION_FOR_PED", "h,b->", ped, true)
    else
        try("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, UNARMED, true, 0, false, false, 0)
        try("WEAPON::_DISABLE_WEAPON_SELECTION_FOR_PED", "h,b,i32->", ped, true, 0)
    end
end

function G.holster(ped: string)
    try("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, UNARMED, true, 0, false, false, 0)
end

function G.weapon_in_hand(ped: string): number
    local out = buffer.create(16)
    local ok, any = try("WEAPON::GET_CURRENT_PED_WEAPON", "h,buf,i32,b->b", ped, out, 0, true)
    return if ok and any == true then buffer.readu32(out, 0) else UNARMED
end

function G.take_weapon(ped: string, weapon: number)
    try("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, weapon, false, 0, false, false, 0)
end

-- What the real bed gives: normal recovery, a longer stamina bar, stamina and special ability full. Health too, as the guides say.
function G.rested(ped: string)
    G.normal_recovery(ped)
    G.stamina_boost(ped, true)
    try("PED::_RESTORE_PED_STAMINA", "h,f32->", ped, 1.0)
    try("PLAYER::_CHANGE_PED_SPECIAL_ABILITY_METER", "h,i32,f32,b,b->", ped, 0, 1.0, false, false)
    local ok, most = pcall(vise.native.call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", ped, false)
    if ok and type(most) == "number" and most > 0 and N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped) < most then
        try("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", ped, most, string.rep("\0", 16), false, false)
    end
end

-- The d-pad, or the arrow keys.
function G.arrow(way: string): boolean
    return vise.input.pad_just_pressed("DPAD_" .. way) == true or vise.input.just_pressed(way) == true
end

function G.block_movement()
    for _, control in BLOCKED do
        pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, vise.joaat(control), true)
    end
end

-- True when Y went down; the game's own "get in" (driver's seat through the side door) is stopped for the frame.
function G.take_enter(): boolean
    local control = vise.joaat("INPUT_ENTER")
    -- A disabled button cannot be read, so read it first; disabling only lasts for the frame.
    local pressed = N("PAD::IS_CONTROL_JUST_PRESSED", "i32,u32->b", 0, control) == true
        or N("PAD::IS_CONTROL_JUST_PRESSED", "i32,u32->b", 0, PROMPT_INPUT) == true
    N("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, true)
    return pressed
end

-- True while Y is down inside the RV. Keeps the game's own use of it (walking to the driver's seat) off.
function G.y_down(): boolean
    local control = vise.joaat("INPUT_ENTER")
    local down = N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, control) == true
        or N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, PROMPT_INPUT) == true
    N("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, true)
    return down
end

function G.exit_held(): boolean
    for _, control in EXIT_BUTTONS do
        if N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, vise.joaat(control)) == true then
            return true
        end
    end
    return false
end

-- RV-local line test. Returns the RV-local hit point, or nil when nothing is in the way.
function G.probe(rv: string, a: Vec, b: Vec, flags: number): (number?, number?, number?)
    local ax, ay, az = G.world(rv, a)
    local bx, by, bz = G.world(rv, b)
    local id = N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
        ax, ay, az, bx, by, bz, flags, G.player(), 4)
    local hit, at = buffer.create(16), buffer.create(16)
    N("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32", id, hit, at, buffer.create(16), buffer.create(16), false)
    if buffer.readi32(hit, 0) == 0 then
        return nil, nil, nil
    end
    return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", rv,
        buffer.readf32(at, 0), buffer.readf32(at, 4), buffer.readf32(at, 8))
end

local camera: number? = nil

function G.camera(rv: string, from: Vec, at: Vec, fov: number, is_cut: boolean?)
    local cam = camera
    local fresh = cam == nil
    if cam == nil then
        cam = N("CAMERA::CREATE_CAMERA", "u32,b->i32", vise.joaat("DEFAULT_SCRIPTED_CAMERA"), true)
        camera = cam
    end
    local x, y, z = G.world(rv, from)
    local tx, ty, tz = G.world(rv, at)
    N("CAMERA::SET_CAM_COORD", "i32,v3,b->", cam, x, y, z, fresh or is_cut == true)
    N("CAMERA::POINT_CAM_AT_COORD", "i32,v3->", cam, tx, ty, tz)
    N("CAMERA::SET_CAM_FOV", "i32,f32->", cam, fov)
    if fresh or is_cut == true then -- a closing phone (or another script's camera) takes the view, so claim it on every cut
        try("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
        N("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
    end
end

-- Whether the camera is on, but something else has the picture (a phone that just closed).
function G.camera_lost(): boolean
    if camera == nil then
        return false
    end
    local ok, on = pcall(vise.native.call, "CAMERA::IS_CAM_RENDERING", "i32->b", camera)
    return ok and on == false
end

local function camera_on(): boolean
    return camera ~= nil
end

function G.camera_off()
    local cam = camera
    if cam == nil then
        return
    end
    camera = nil
    try("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
    try("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
end

-- ---------------------------------------------------------------- state
local rv: string? = nil -- the Moocher nearby
local frozen = false -- true while this script holds it still
local partner: string? = nil -- the other protagonist while in the RV with the player
local partner_tries = 0
local hangout = 1 -- the partner's spot inside (HANGOUTS), 0 for wherever they were put
local hang_phase = "posed" -- posed, rising, walking, waiting (by a seat), settling
local hang_time = 0.0
local hang_stay = 30.0
local hang_next = 1
local inside_ped: string? = nil -- who the player was when last seen inside
local prompts: { [string]: number } = {}
local menu: number? = nil
local job: (() -> ())? = nil -- the running sequence
local run_number = 0 -- goes up whenever a sequence must stop
local frame_dt = 0.0
local STOPPED = "sequence stopped"
local wake = 1
local scan_in = 0.0
local held = 0.0
local was_driving = false
local still = 0.0 -- seconds stopped without gas or brake
local door_open = false -- this script holds the side door open
local in_bed = false -- from the first step into bed until standing again
local refused = false -- told "not level"; wait for the button to be let go
local y_time = 0.0 -- how long Y has been down inside
local y_spent = true -- Y already did something: wait until it is let go

local function clear_prompts()
    for key, id in prompts do
        G.prompt_off(id)
        prompts[key] = nil
    end
end

-- The RV's fittings: made when a parked Moocher is near, fixed to it, and then they go wherever it goes.
-- One at a time, under the ground and without collision: made in place they are solid, and push the RV over.
local fitted: { [number]: string } = {}
local fitted_rv: string? = nil
local fit_tries: { [number]: number } = {}
local making: { i: number, left: number }? = nil
local fit_in = 0.0

-- The one being made, once it is there.
local function take_made(): string?
    local m, vehicle = making, fitted_rv
    if m == nil or vehicle == nil or not G.exists(vehicle) then
        return nil
    end
    local p = PROPS[m.i]
    local model = G.model(p.model)
    for _, o in G.objects(vehicle, MAKE_Z) do
        if o.model == model and not G.attached(o.entity, vehicle) then
            G.untouchable(o.entity)
            return o.entity
        end
    end
    return nil
end

-- The room for walking upright (see PROPS). Open only while someone is on foot inside and nothing else is going on.
local room_open = false
local room_failed = false
local room_frames = 0 -- since it opened; the panels take a moment to hold someone up
local room_ped: string? = nil -- who walks upright in it

-- The RV's own body, while it is switched off (see reach_through).
local bodiless: string? = nil
local still_mate: string? = nil -- the partner, held in place meanwhile

local function body_back()
    local vehicle = bodiless
    bodiless = nil
    if G.exists(vehicle) then
        pcall(G.body, vehicle, true)
    end
    if G.exists(still_mate) then
        pcall(G.freeze, still_mate, false)
    end
    still_mate = nil
end

local function close_room()
    if bodiless ~= nil then
        body_back()
    end
    if not room_open then
        return
    end
    room_open = false
    if G.exists(room_ped) then
        G.fit_feet(room_ped :: string, true)
    end
    room_ped = nil
    -- The RV's own floor first.
    pcall(G.collide, G.player())
    if inside_ped ~= nil and G.exists(inside_ped) then
        pcall(G.collide, inside_ped)
    end
    if partner ~= nil and G.exists(partner) then
        pcall(G.collide, partner)
    end
    for i, p in PROPS do
        local entity = fitted[i]
        if p.room and G.exists(entity) then
            G.untouchable(entity)
            pcall(G.freeze, entity, false)
            if G.exists(fitted_rv) then
                pcall(G.attach, entity, fitted_rv :: string, p.at, p.turn)
            end
        end
    end
end

-- The unseen floor at the right height for who walks on it.
local function lay_floor(vehicle: string, ped: string)
    for i, p in PROPS do
        if p.room and G.exists(fitted[i]) then
            G.lift(fitted[i], vehicle, { p.at[1], p.at[2], if G.male(ped) then FLOOR_HIM else FLOOR_HER })
        end
    end
end

-- The nearest spot of the room.
local function room_spot(x: number, y: number): (number, number)
    local bx, by, best = x, y, math.huge
    for _, r in ROOM do
        local cx, cy = math.clamp(x, r[1], r[2]), math.clamp(y, r[3], r[4])
        local far = (cx - x) ^ 2 + (cy - y) ^ 2
        if far < best then
            bx, by, best = cx, cy, far
        end
    end
    return bx, by
end

-- Every frame while the player is on foot inside.
local function keep_room(vehicle: string, ped: string)
    if room_failed or fitted_rv ~= vehicle then
        return
    end
    for i, p in PROPS do
        if p.room and not G.exists(fitted[i]) then
            close_room()
            return
        end
    end
    if not room_open then
        room_open, room_frames = true, 0
        for i, p in PROPS do
            if p.room then
                G.solid(fitted[i], vehicle)
            end
        end
    end
    room_frames += 1
    if room_frames < ROOM_FRAMES then
        return
    end
    local x, y, z = G.offset(vehicle, ped)
    local rx, ry = room_spot(x, y)
    if room_ped ~= ped then
        if G.exists(room_ped) then
            G.fit_feet(room_ped :: string, true)
        end
        room_ped = ped
        G.fit_feet(ped, not G.male(ped))
        lay_floor(vehicle, ped)
        G.ghost(ped, vehicle)
        z = (if G.male(ped) then FLOOR_HIM else FLOOR_HER) + 0.9
        G.lift(ped, vehicle, { rx, ry, z })
    elseif z >= 0.55 and (rx - x) ^ 2 + (ry - y) ^ 2 > 0.0001 then
        G.lift(ped, vehicle, { rx, ry, z })
    end
    if z < 0.55 then
        log("fell through the floor, back to the RV's own")
        room_failed = true
        close_room()
        G.place(ped, vehicle, { math.clamp(x, -0.2, 0.5), math.clamp(y, -3.9, 1.2), RV.floor + 1.0 }, G.turn(vehicle, ped))
    end
end

-- The game greys out the coffee and the water when the RV's body is between them and the player, and it is, for someone on
-- the unseen floor. So that body is switched off while they look at one of them from close by, and until the pouring or the
-- washing is done. The RV is held still and the player walks on the unseen floor; the partner is held in place meanwhile.
local through_time = 0.0
local tilt_left, tilt_from = 0.0, 0.0
local through_hold = 0.0 -- seconds left of washing: the game does not say when that is over
local function reach_through(vehicle: string, ped: string, key: string?, dt: number)
    if not room_open or room_frames < ROOM_FRAMES then
        return
    end
    local on = bodiless ~= nil
    local target = if key ~= nil then THROUGH[key] else nil
    local off = if target ~= nil then G.off_view(vehicle, target) else math.pi
    through_hold -= dt
    if on and key == "sink" and y_time > 0.5 then
        if through_hold <= 0 then
            tilt_left, tilt_from = 2.0, G.view_pitch()
        end
        through_hold = WASH_SECONDS
    end
    -- Bent over the basin the head is at the cupboard: the view goes down to the hands. Not if the stick turns it up instead.
    if through_hold > 0 and tilt_left > 0 then
        tilt_left -= dt
        local pitch = G.view_pitch()
        if pitch > WASH_PITCH and pitch < tilt_from + 0.15 then
            G.look_down()
        end
    end
    local want = target ~= nil and (off < (if on then 1.35 else 1.1) or G.using_item(ped) or through_hold > 0)
    if want == on then
        through_time = 0.0
        return
    end
    through_time += dt
    if through_time < 0.15 then
        return
    end
    through_time = 0.0
    if not want then
        body_back()
        return
    end
    still_mate = partner
    if G.exists(still_mate) then
        pcall(G.freeze, still_mate, true)
    end
    bodiless = vehicle
    G.body(vehicle, false)
end

-- Copies of the fittings that are not in use: one that took too long to appear gets made again, and then there are two (two
-- coffee makers in one place gave two prompts).
local function clear_doubles(vehicle: string)
    local ours: { [string]: boolean }, kinds: { [string]: boolean } = {}, {}
    for i, p in PROPS do
        kinds[G.model(p.model)] = true
        if fitted[i] ~= nil then
            ours[fitted[i]] = true
        end
    end
    for _, height in { MAKE_Z, 1.0 } do
        for _, o in G.objects(vehicle, height) do
            if kinds[o.model] and not ours[o.entity] and (G.attached(o.entity, vehicle) or not G.held(o.entity)) then
                local x, y, z = G.offset(vehicle, o.entity)
                if math.abs(x) < 1.3 and y > -5.2 and y < 4 and (z < -3 or (z > -0.3 and z < 2.1)) then
                    log("removed a second " .. o.model)
                    G.delete(o.entity)
                end
            end
        end
    end
end

local function unfit()
    close_room()
    room_failed = false
    local late = take_made()
    if late ~= nil then
        G.delete(late)
    end
    making = nil
    for i, entity in fitted do
        G.delete(entity)
        fitted[i] = nil
    end
    fitted_rv = nil
    table.clear(fit_tries)
end

-- Every frame, for the RV the script is looking at.
local function keep_fitted(vehicle: string?, dt: number)
    if fitted_rv ~= nil and (not G.exists(fitted_rv) or (vehicle ~= nil and vehicle ~= fitted_rv)) then
        unfit()
    end
    if vehicle == nil then
        return
    end
    local m = making
    if m ~= nil then
        local made = take_made()
        if made ~= nil then
            local p = PROPS[m.i]
            G.attach(made, vehicle, p.at, p.turn)
            if p.room then
                G.unseen(made)
            elseif p.clear then
                G.see_through(made)
            end
            fitted[m.i] = made
            making = nil
        else
            m.left -= dt
            if m.left <= 0 then
                making = nil
                if fit_tries[m.i] >= PROP_TRIES then
                    log("could not fit " .. PROPS[m.i].model)
                end
            end
        end
        return
    end
    fit_in -= dt
    if fit_in > 0 or not G.parked(vehicle) then
        return
    end
    for i, p in PROPS do
        if not G.exists(fitted[i]) and (fit_tries[i] or 0) < PROP_TRIES then
            fitted[i] = nil
            fitted_rv = vehicle
            fit_tries[i] = (fit_tries[i] or 0) + 1
            making = { i = i, left = 2.0 }
            -- The long panels of the room are made in the middle, where take_made looks.
            G.make(vehicle, p.model, if p.room then { 0, -2.2, MAKE_Z } else { p.at[1], p.at[2], MAKE_Z })
            return
        end
    end
    clear_doubles(vehicle)
    fit_in = 0.5 -- nothing to do: look again later
end

-- Shows this prompt and no other.
local function show_prompt(wanted: string?)
    for key, id in prompts do
        if key ~= wanted or not Prompt.exists(id) then
            G.prompt_off(id)
            prompts[key] = nil
        end
    end
    if wanted ~= nil and prompts[wanted] == nil then
        local spot = SPOTS[wanted]
        local id = G.prompt(rv :: string, spot.at, spot.text)
        if id ~= nil then
            prompts[wanted] = id
        else
            log("no prompt " .. wanted)
        end
    end
end

-- The nearest of these spots that the player is close to and facing.
local AT_TABLE: { [string]: boolean } = { apple = true, sit2 = true, sit3 = true }
local function reachable(vehicle: string, ped: string, keys: { string }): string?
    local x, y = G.offset(vehicle, ped)
    local turn = G.turn(vehicle, ped)
    local best: string?, best_distance = nil, math.huge
    local at_table: string?, best_facing = nil, -1.0
    for _, key in keys do
        local spot = SPOTS[key]
        local dx, dy = spot.at[1] - x, spot.at[2] - y
        local distance = math.sqrt(dx * dx + dy * dy)
        -- Headings turn left from the RV's nose.
        local facing = if distance < 0.4 then 1 else (dy * math.cos(turn) - dx * math.sin(turn)) / distance
        if distance <= spot.reach and facing >= (spot.facing or FACING) and distance < best_distance then
            best, best_distance = key, distance
        end
        if AT_TABLE[key] and distance <= spot.reach and facing > best_facing then
            at_table, best_facing = key, facing
        end
    end
    return if best ~= nil and AT_TABLE[best] then at_table else best
end

-- True when the RV stands level enough. Otherwise tells the player to find a better spot.
local level_told = 0.0
local function level_enough(vehicle: string): boolean
    local pitch, roll = G.tilt(vehicle)
    if math.abs(pitch) <= MAX_TILT and math.abs(roll) <= MAX_TILT then
        return true
    end
    log(string.format("refused, tilted %.1f / %.1f degrees", math.deg(pitch), math.deg(roll)))
    -- The game's own small box at the left edge.
    local now = vise.perf.now_ms()
    if now < level_told then
        return false -- still up
    end
    level_told = now + 6000
    local ok, shown, why = pcall(GameUI.notice, "tip", "", "The RV isn't level. Find a flatter spot to park.", { seconds = 6 })
    if not ok or not shown then
        log("notification failed: " .. tostring(if ok then why else shown))
    end
    return false
end

-- Stands the partner inside with their phone, at this spot or the usual one. Without a held pose the game's companion
-- logic walks them out of the RV.
local function partner_stands(at: Vec?, turn: number?, index: number?)
    local mate = partner
    if mate ~= nil and G.exists(mate) then
        local i = index or (if at == nil then 1 else 0)
        local h = HANGOUTS[i]
        local spot = at or h.at
        local facing = turn or (if h ~= nil then h.turn else 0)
        G.collide(mate)
        -- On their feet first: posed straight from a seat they end up at seat height, waist-deep in the floor.
        G.place(mate, rv :: string, { spot[1], spot[2], spot[3] + 1.0 }, facing)
        local pose = if h ~= nil then h.pose else STAND_POSE
        if h ~= nil and h.also ~= nil and math.random(#h.also + 1) > 1 then
            pose = h.also[math.random(#h.also)]
        end
        G.pose(mate, rv :: string, spot, pose, facing, true)
        hangout, hang_phase, hang_time = i, "posed", 0.0
        -- Anywhere else (the doorway, where a switch left them) is in the aisle: only for a moment.
        hang_stay = if h ~= nil then math.random(STAY_SECONDS[1], STAY_SECONDS[2]) else AISLE_SECONDS
    end
end

-- Another spot for the partner: not where the player stands, and not past them (the aisle is one person wide).
local function next_hangout(vehicle: string, ped: string, mate: string): number?
    local px, py = G.offset(vehicle, ped)
    local _, my = G.offset(vehicle, mate)
    local options = {}
    for i, h in HANGOUTS do
        local y = h.at[2]
        local in_way = px > -0.5 and py > math.min(my, y) - 0.3 and py < math.max(my, y) + 0.3
        if i ~= hangout and math.abs(px - h.at[1]) + math.abs(py - y) > 1.4 and not in_way then
            table.insert(options, i)
        end
    end
    if #options == 0 then
        return nil
    end
    return options[math.random(#options)]
end

-- Gives the partner back to the game, outside the RV or in its passenger seat.
local function partner_leaves(to_seat: boolean)
    local mate = partner
    partner = nil
    partner_tries = 0
    if mate == nil then
        return
    end
    local ok, why = pcall(function()
        if not G.exists(mate) or not G.exists(rv) then
            return
        end
        local vehicle = rv :: string
        G.no_crouch(mate, false)
        G.collide(mate)
        G.clear(mate)
        if G.in_rv_seat(mate, vehicle) then
            return
        elseif to_seat and G.seat_free(vehicle, 0) then
            G.seat(mate, vehicle, 0)
        else
            G.place(mate, vehicle, RV.partner_outside, 0)
        end
    end)
    if not ok then
        log("partner could not leave: " .. tostring(why))
    end
end

-- The partner's own time inside, checked twice a second: a while at one spot, then up (with the pose's own moves) and
-- over to another one, never where the player stands.
local function partner_idle(dt: number)
    local mate, vehicle = partner, rv :: string
    if mate == nil or not G.exists(mate) then
        return
    end
    hang_time += dt
    if hang_phase == "posed" then
        local h = HANGOUTS[hangout]
        local _, _, height = G.offset(vehicle, mate)
        local sunk = height < (if h ~= nil then h.low else 0.8)
        if sunk or not G.posed(mate) then
            partner_tries += 1
            if partner_tries <= 3 then
                log(if sunk then "partner is too low, standing them up again" else "partner moved off, standing them inside again")
                partner_stands(nil, nil, if h ~= nil then hangout else 1)
            else
                log("partner will not stay inside, so they wait outside")
                partner_leaves(false)
            end
        elseif hang_time > hang_stay then
            local choice = next_hangout(vehicle, G.player(), mate)
            local seated = h ~= nil and h.from ~= nil
            if choice == nil or (seated and N("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", mate) == true) then
                return -- later
            end
            hang_next, hang_time = choice :: number, 0.0
            if seated and h ~= nil then
                local from = h.from :: Vec
                G.place(mate, vehicle, from, math.pi / 2)
                hang_phase = "rising"
            else
                hang_phase = "rising"
                G.wake(mate)
            end
        end
    elseif hang_phase == "rising" then
        if not G.posed(mate) or hang_time > 4 then
            local to = HANGOUTS[hang_next]
            G.collide(mate)
            G.go_to(mate, vehicle, to.from or { to.at[1], to.at[2], RV.floor + 1.0 })
            hang_phase, hang_time = "walking", 0.0
        end
    elseif hang_phase == "walking" then
        local to = HANGOUTS[hang_next]
        local goal = to.from or to.at
        local x, y = G.offset(vehicle, mate)
        if (math.abs(x - goal[1]) < 0.35 and math.abs(y - goal[2]) < 0.35) or hang_time > 6 then
            if to.from == nil then
                G.pose(mate, vehicle, to.at, to.pose, to.turn, true, true)
                hang_phase, hang_time = "settling", 0.0
            else
                -- Facing the table, phone out, until the player looks away.
                G.pose(mate, vehicle, { x, y, RV.floor }, STAND_POSE, math.pi / 2, true)
                hang_phase, hang_time = "waiting", 0.0
            end
        end
    elseif hang_phase == "waiting" then
        -- Not for long: they are in the aisle.
        if hang_time > SIT_WAIT_SECONDS or N("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", mate) ~= true then
            partner_stands(nil, nil, hang_next)
        end
    elseif hang_time > 6 then
        local to = HANGOUTS[hang_next]
        local x, y = G.offset(vehicle, mate)
        if math.abs(x - to.at[1]) + math.abs(y - to.at[2]) < 0.8 then
            log("partner did not sit down, putting them there")
            partner_stands(nil, nil, hang_next)
        else
            -- Blocked (by the player, most likely): they wait a moment where they are, then try another spot.
            log("partner could not get through, tries again")
            partner_stands({ x, y, RV.floor }, G.turn(vehicle, mate))
        end
    elseif G.posed(mate) then
        G.collide(mate)
        hangout, hang_phase, hang_time = hang_next, "posed", 0.0
        hang_stay = math.random(STAY_SECONDS[1], STAY_SECONDS[2])
        partner_tries = 0
    end
end

local function hold_rv(vehicle: string)
    if not frozen then
        frozen = true
        G.freeze(vehicle, true)
    end
end

-- Coming into the back of the RV puts away what is in the hand; the wheel still works there, except while a scene plays
-- (bed, bench, coffee...). Outside, the weapon held before comes back to the hand unless another was picked inside.
local disarmed: string? = nil
local had_weapon = UNARMED
local scene_block = false

local function weapons_back()
    local ped = disarmed
    if ped ~= nil then
        disarmed = nil
        scene_block = false
        if G.exists(ped) then
            G.weapons(ped, true)
            if had_weapon ~= UNARMED and G.weapon_in_hand(ped) == UNARMED then
                G.take_weapon(ped, had_weapon)
            end
        end
    end
end

local function weapons_away(ped: string)
    if disarmed ~= ped then
        weapons_back()
        had_weapon = G.weapon_in_hand(ped)
        disarmed = ped
        G.holster(ped)
    end
end

local function release_rv()
    close_room()
    weapons_back()
    inside_ped = nil
    G.no_crouch(G.player(), false)
    if frozen then
        frozen = false
        if G.exists(rv) then
            pcall(G.freeze, rv :: string, false)
        end
    end
end

local function close_menu()
    if menu ~= nil then
        pcall(vise.gameui.group_close, menu)
        menu = nil
    end
end

-- Puts everything back, whatever was going on.
local held_seat: string? = nil -- who is held still at the table, with the phone out (see at_table)

local function let_go()
    local ped = held_seat
    held_seat = nil
    if ped ~= nil and G.exists(ped) then
        pcall(G.freeze, ped, false)
    end
end

local function reset(reason: string)
    log("reset: " .. reason)
    local from_seat = held_seat ~= nil
    let_go()
    local was_busy = job ~= nil
    job = nil
    run_number += 1
    close_menu()
    clear_prompts()
    G.camera_off()
    G.pause_clock(false)
    G.quiet(false)
    pcall(close_room)
    pcall(function()
        local ped = G.player()
        G.collide(ped)
        if in_bed or from_seat or G.posed(ped) then
            if G.exists(rv) then
                G.place(ped, rv :: string, RV.by_bed, 0)
            else
                N("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
            end
        elseif was_busy and N("ENTITY::IS_ENTITY_DEAD", "h,b->b", ped, false) ~= true then
            G.clear(ped) -- halfway through the door
        end
    end)
    in_bed = false
    if door_open then
        door_open = false
        if G.exists(rv) then
            G.side_door(rv :: string, false)
        end
    end
    partner_leaves(false)
    G.fade_in(300)
end

-- ---------------------------------------------------------------- sequences (run in the second tick handler, which may WAIT)
local function next_frame(): number
    local mine = run_number
    WAIT(0)
    if frozen then
        G.block_switch()
    end
    if run_number ~= mine then
        error(STOPPED, 0)
    end
    return frame_dt
end

local function wait(seconds: number, each: ((t: number) -> ())?)
    local t = 0.0
    while t < seconds do
        t += next_frame()
        G.block_movement()
        if each ~= nil then
            each(math.min(t / seconds, 1))
        end
    end
end

local function fade_out(ms: number, each: ((t: number) -> ())?)
    G.fade_out(ms)
    wait(ms / 1000 + 0.1, each)
    local extra = 0.0
    while not G.faded_out() and extra < 2 do
        extra += next_frame()
    end
end

local follow_from: Vec? = nil -- where the third-person camera is, nil while it is not in use

-- Draws a shot at progress t (0..1). `is_cut` marks the first frame after another shot.
local function shoot(shot: any, t: number, is_cut: boolean?)
    follow_from = nil
    local f, a, d = shot.from, shot.at, shot.drift
    G.camera(rv :: string, { f[1] + d[1] * t, f[2] + d[2] * t, f[3] + d[3] * t }, a, shot.fov, is_cut)
end

-- Puts the player on their feet inside, behind another shot.
local function player_inside(p: Vec, turn: number)
    local ped = G.player()
    G.no_crouch(ped, true)
    G.place(ped, rv :: string, p, turn)
    inside_ped = ped
end

-- Keeps a shot running while the game camera turns round behind the player, then cuts to it.
local function is_inside(vehicle: string, ped: string): boolean
    local x, y, z = G.offset(vehicle, ped)
    local b = RV.inside
    return math.abs(x) < b.x and y > b.y_min and y < b.y_max and z > b.z_min and z < b.z_max
end

-- Inside, the view starts out as set and is then the player's to change; it stays that way behind the shots. The view they had
-- before comes back outside.
local view_before: boolean? = nil
local view_now: boolean? = nil -- first person, for this stay inside
local view_read: boolean? = nil -- what the game said last
local view_time = 0.0 -- in play since the last change

-- A change of ours takes up to a second to hold. Only once it has held for a while is a change away from it the player's.
local function inside_view(dt: number?)
    local first = G.first_person()
    if view_before == nil then
        view_before, view_now, view_time = first, Settings.first, 0.0
    end
    if dt == nil then
        view_time = 0.0
    elseif G.phone_out() then
        view_time = 0.0
        G.set_first_person(true) -- the game's own way to hold it up, in there
        return
    end
    view_time += dt or 0
    if first ~= view_read then
        if view_time > 1.5 and view_read == view_now then
            view_now = first
            log("the player changed the view")
        end
        view_read, view_time = first, 0.0
    end
    if first ~= view_now then
        G.set_first_person(view_now :: boolean)
    end
end

-- Third person inside: between the RV's walls the game's own camera ends up in the player's head. This one keeps behind the
-- shoulder instead, looks where the game's does and stays in the free space: { left, right, back, front, low, high }.
local FREE = {
    { -0.33, 0.5, -3.95, 1.7, 0.4, 1.7 }, -- the aisle
    { -0.7, 0.6, -0.65, 1.7, 0.5, 1.7 }, -- behind the front seats
    { -0.9, 0.8, 1.6, 2.2, 1.2, 1.5 }, -- over the dashboard
    { -1.1, 0.5, -2.5, 0.1, 1.1, 1.28 }, -- over the table, under the cupboards
    { 0.0, 0.9, -2.55, 0.1, 1.1, 1.28 }, -- over the sink
    { -1.0, 1.1, -5.5, -3.95, 0.95, 1.7 }, -- over the bed
}
local FOLLOW_FAR, FOLLOW_FOV = 1.4, 60
local FOLLOW_SIDES = { 0.25, -0.25, 0.55, -0.55, 0.9, -0.9 } -- metres beside the head
local follow_side = FOLLOW_SIDES[1]
local follow_aim = 0.0

local function is_free(x: number, y: number, z: number): boolean
    for _, b in FREE do
        if x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4] and z >= b[5] and z <= b[6] then
            return true
        end
    end
    return false
end

local function unfollow()
    if follow_from ~= nil then
        follow_from = nil
        G.camera_off()
    end
end

local function follow(dt: number)
    local vehicle, ped = rv :: string, G.player()
    if view_now ~= false or G.phone_out() then
        unfollow()
        return
    end
    if G.camera_lost() then
        unfollow()
    end
    local yaw, pitch = G.view(vehicle)
    local x, y, z = G.offset(vehicle, ped)
    z += 0.5 -- the neck
    local flat = math.cos(pitch)
    local dx, dy, dz = -math.sin(yaw) * flat, math.cos(yaw) * flat, math.sin(pitch)
    local rx, ry = math.cos(yaw), math.sin(yaw)
    local best, score = nil, -math.huge
    for _, side in FOLLOW_SIDES do
        for step = 0, 10 do
            local far = FOLLOW_FAR - step * 0.1
            local s = far - 0.5 * math.abs(side) + (if side == follow_side then 0.12 else 0)
            if s <= score then
                break
            end
            local px, py = x + rx * side - dx * far, y + ry * side - dy * far
            local high = math.clamp(z - dz * far, 0.5, 1.7)
            local pz = if is_free(px, py, high) then high elseif is_free(px, py, 1.27) then 1.27 else nil
            -- Nothing in between, either.
            if pz ~= nil and is_free((x + px) / 2, (y + py) / 2, 1.27) and is_free((x + 3 * px) / 4, (y + 3 * py) / 4, 1.27) then
                s -= 0.4 * math.abs(pz - high)
                if s > score then
                    best, score, follow_side = { px, py, pz }, s, side
                end
                break
            end
        end
    end
    local from = follow_from
    local seated = z < 1.3
    if best == nil and not seated then
        best = { math.clamp(x - dx * 0.5, -0.33, 0.5), y - dy * 0.5, 1.6 }
    elseif best == nil then -- a wall right behind the seat: from across the table
        G.camera(vehicle, { 0.1, y + 1.9, 1.45 }, { x, y + 0.2, z - 0.05 }, 50, follow_from == nil)
        follow_from = { 0.1, y + 1.9, 1.45 }
        return
    end
    local to = best :: Vec
    local is_cut = from == nil
    if from ~= nil then
        local k = 1 - math.exp(-10 * dt)
        to = { from[1] + (to[1] - from[1]) * k, from[2] + (to[2] - from[2]) * k, from[3] + (to[3] - from[3]) * k }
    end
    follow_from = to
    follow_aim += (math.clamp(follow_side, -0.25, 0.25) - follow_aim) * (if is_cut then 1 else 1 - math.exp(-6 * dt))
    local ax, ay = x + rx * follow_aim, y + ry * follow_aim -- beside the head: it would hide the prompts
    G.camera(vehicle, to, { ax + dx * 1.5, ay + dy * 1.5, z + dz * 1.5 }, FOLLOW_FOV, is_cut)
end

-- From a shot back to play.
local function end_shot()
    if view_now == false and G.exists(rv) and is_inside(rv :: string, G.player()) then
        follow(0)
    else
        G.camera_off()
    end
end

local function outside_view()
    unfollow()
    local before = view_before
    view_before, view_now = nil, nil
    if before ~= nil and before ~= G.first_person() then
        G.set_first_person(before)
    end
end

local function cut_to_game(shot: any, from: number, to: number)
    -- Set the view now: the game camera takes a moment to get into (or out of) first person.
    if G.exists(rv) and is_inside(rv :: string, G.player()) then
        inside_view()
    else
        outside_view()
    end
    wait(0.5, function(t)
        shoot(shot, from + (to - from) * t * 0.6)
    end)
    G.camera_behind()
    wait(0.3, function(t)
        shoot(shot, from + (to - from) * (0.6 + t * 0.4))
    end)
    end_shot()
end

local function in_doorway(ped: string): boolean
    local x, _, z = G.offset(rv :: string, ped)
    return x < 0.75 and z > 0.9
end

-- The partner comes in behind the player, who can walk around but not use anything yet.
local function partner_follows()
    local mate, vehicle = partner, rv :: string
    if mate == nil or not G.exists(mate) then
        return
    end
    local t = 0.0
    while t < DOOR_SECONDS do
        local dt = next_frame()
        t += dt
        inside_view(dt) -- the view stays the player's meanwhile
        follow(dt)
        local x, y = G.offset(vehicle, mate)
        if in_doorway(mate) and y > 0.85 then
            -- Stop here, before they sit down.
            partner_stands({ x, math.min(y, 1.5), RV.floor }, G.turn(vehicle, mate))
            log("partner came in")
            return
        end
    end
    log("partner did not get through the door, placing them inside")
    partner_stands()
end

local function come_in()
    local vehicle, ped = rv :: string, G.player()
    partner = G.partner(vehicle)
    partner_tries = 0
    log(if partner ~= nil then "both go inside" else "the player goes inside alone")
    hold_rv(vehicle)
    local mate = partner
    local follows = false
    if mate ~= nil then
        if G.in_rv_seat(mate, vehicle) then
            -- The way in needs the passenger seat empty, and they often stay in it after a drive.
            log("partner gets up from their seat")
            partner_stands()
            G.no_crouch(mate, true)
        else
            follows = true
            -- Out of the player's way, and no running round to the driver's door.
            local x, y = G.offset(vehicle, mate)
            if x > 1 and x < 3.4 and math.abs(y) < 1.3 then
                G.place(mate, vehicle, RV.partner_outside, math.pi / 2)
            else
                G.clear(mate)
            end
            G.stand_still(mate)
        end
    end
    local t = 0.0
    local function watch()
        t += next_frame()
        G.block_movement()
        shoot(DOOR_SHOT, math.min(t / DOOR_SHOT.seconds, 1))
    end
    shoot(DOOR_SHOT, 0, true)
    if G.seat_free(vehicle, 0) then
        G.walk_in(ped, vehicle)
        while t < DOOR_SECONDS and not in_doorway(ped) and not G.in_rv_seat(ped, vehicle) do
            watch()
        end
        if in_doorway(ped) and not G.in_rv_seat(ped, vehicle) then
            -- Out of the doorway on foot, still seen from outside.
            G.clear(ped)
            G.no_crouch(ped, true)
            G.go_to(ped, vehicle, RV.aisle)
            local till = t + 0.35
            while t < till do
                watch()
            end
        else
            log("the player did not get through the door, placing them inside")
        end
    else
        log("someone is in the passenger seat, placing the player inside")
    end
    -- Facing the door when the partner is about to come through it, else the bed.
    player_inside(RV.aisle, if follows then -0.6 else math.pi)
    if follows and mate ~= nil then
        G.no_crouch(mate, true)
        G.clear(mate)
        G.walk_in(mate, vehicle)
    end
    cut_to_game(DOOR_SHOT, math.min(t / DOOR_SHOT.seconds, 1), 1)
    if follows then
        partner_follows()
    end
    door_open = false
    G.side_door(vehicle, false)
end

-- From the driver's seat to the back.
local function climb_back()
    local vehicle = rv :: string
    partner = G.partner(vehicle)
    partner_tries = 0
    log(if partner ~= nil then "both go to the back" else "the player goes to the back alone")
    G.engine_off(vehicle)
    hold_rv(vehicle)
    shoot(SHOTS.cab, 0, true)
    player_inside(RV.from_cab, math.pi)
    local mate = partner
    if mate ~= nil then
        G.no_crouch(mate, true)
    end
    partner_stands()
    G.go_to(G.player(), vehicle, RV.aisle)
    wait(1.3, function(t)
        shoot(SHOTS.cab, t * 0.6)
    end)
    cut_to_game(SHOTS.cab, 0.6, 1)
end

-- The game's own way out: sat in the passenger seat, whose way in is the side door, its exit walks back through the RV
-- and out of that door, opening and closing it. (From the driver's seat it uses the driver's door.) `each(t, x)` runs every frame with the RV-local x (the door side is +x). True once they stand outside.
local function out_by_door(ped: string, seat: number, each: (t: number, x: number) -> ()): boolean
    local vehicle = rv :: string
    G.clear(ped)
    G.collide(ped)
    if not G.seat_free(vehicle, seat) then
        G.no_crouch(ped, false)
        return false
    end
    G.seat(ped, vehicle, seat)
    G.leave(ped, vehicle)
    local t = 0.0
    while t < DOOR_SECONDS do
        t += next_frame()
        local x, _, z = G.offset(vehicle, ped)
        each(t, x)
        if x > 1.6 and z < 0.4 and not G.in_rv_seat(ped, vehicle) then
            G.no_crouch(ped, false)
            return true
        end
    end
    G.clear(ped)
    G.no_crouch(ped, false)
    return false
end

local function go_out()
    local vehicle, ped = rv :: string, G.player()
    G.engine_off(vehicle)
    -- Inside first, looking forward: getting up from the driver's seat and walking back to the door. Outside from the door on.
    local outside_from: number? = nil
    shoot(SHOTS.cab, 0.4, true)
    local function watch(t: number, x: number)
        G.block_movement()
        if outside_from == nil and (x > 0.75 or t > 6) then
            outside_from = t
            shoot(DOOR_SHOT, 0, true)
        end
        local from = outside_from
        if from == nil then
            shoot(SHOTS.cab, 0.4 + math.min(t / 10, 0.6))
        else
            shoot(DOOR_SHOT, math.min((t - from) / DOOR_SHOT.seconds, 0.7))
        end
    end
    local left = out_by_door(ped, 0, watch)
    if not left then
        log("the player did not get out of the door, placing them outside")
        G.place(ped, vehicle, RV.outside, -math.pi / 2)
    end
    inside_ped = nil
    if outside_from == nil then
        outside_from = 0
        shoot(DOOR_SHOT, 0.5, true)
    end
    local mate = partner
    if mate ~= nil and G.exists(mate) then
        local out = out_by_door(mate, 0, function(t: number, _x: number)
            -- Stay outside: the game camera would sit in the open doorway.
            G.block_movement()
            shoot(DOOR_SHOT, 0.7 + math.min(t / 10, 0.2))
        end)
        if out then
            G.go_to(mate, vehicle, RV.partner_outside)
            partner = nil
            log("partner came out")
        else
            log("partner did not get out of the door")
        end
    end
    -- The game shuts the door behind them; make sure.
    local t = 0.0
    while t < 1.5 and G.door_ajar(vehicle) do
        t += next_frame()
        G.block_movement()
        shoot(DOOR_SHOT, 0.9)
    end
    G.side_door(vehicle, false)
    cut_to_game(DOOR_SHOT, 0.9, 1)
    partner_leaves(false)
    release_rv()
end

-- Walks to the driver's seat and sits down, the game's own moves, while the partner takes the passenger seat.
local function take_wheel()
    local vehicle, ped = rv :: string, G.player()
    local mate = partner
    G.clear(ped)
    G.sit_down(ped, vehicle, -1)
    local mate_sits = mate ~= nil and G.exists(mate) and G.seat_free(vehicle, 0)
    local mate_going = false
    if mate_sits and mate ~= nil then
        G.collide(mate)
        G.wake(mate) -- up from their pose (or walk) first, with its own moves
    end
    local t = 0.0
    while t < 6 do
        t += next_frame()
        G.block_movement()
        if mate_sits and mate ~= nil and not mate_going and (not G.posed(mate) or t > 2.5) then
            mate_going = true
            G.sit_down(mate, vehicle, 0)
        end
        local seated = G.in_rv_seat(ped, vehicle) and not G.seat_free(vehicle, -1)
        if seated and (not mate_sits or mate == nil or G.in_rv_seat(mate, vehicle)) then
            break
        end
    end
    if not G.in_rv_seat(ped, vehicle) then
        log("the player did not sit down, seating them")
        G.clear(ped)
        G.seat(ped, vehicle, -1)
    end
    release_rv()
    partner_leaves(true)
end

-- The menu shot: moves in once and eases to a stop. Its time carries on from one menu to the next.
local menu_time = 0.0
local menu_view: any = SHOTS.menu

local function menu_shot(dt: number, is_cut: boolean?)
    menu_time += dt
    local t = math.min(menu_time / menu_view.seconds, 1)
    shoot(menu_view, 1 - (1 - t) * (1 - t), is_cut)
end

-- Shows a menu and returns the choice number, or 0 when it timed out or could not open.
-- `free`: no shot of its own, and no end to it.
local function choose(choices: { string }, other: (() -> number?)?, free: boolean?): number
    local id, why = vise.gameui.group("", choices)
    if type(id) ~= "number" then
        log("menu failed: " .. tostring(why))
        return 0
    end
    menu = id
    local t = 0.0
    while t < MENU_SECONDS or free do
        local dt = next_frame()
        t += dt
        G.block_movement()
        if not free then
            menu_shot(dt)
        else
            inside_view(dt)
            follow(dt)
        end
        local picked, reason = vise.gameui.group_poll(id)
        local also = if other ~= nil then other() else nil
        if also ~= nil then
            close_menu()
            return also
        end
        if type(picked) == "number" and picked >= 1 then
            menu = nil
            return picked
        elseif picked == false and reason == "not_found" then
            menu = nil
            return 0
        end
    end
    close_menu()
    return 0
end

-- Finds an outside camera spot with a clear view of the RV. Angles are from the RV's nose, clockwise.
local function outside_spot(): (number, number)
    local vehicle = rv :: string
    for _, distance in { 11.0, 8.5 } do
        for _, degrees in { 45, 315, 135, 225, 75, 285, 105, 255 } do
            local clear = true
            for _, swing in { 0, 14 } do
                local a = math.rad(degrees + swing)
                local x, y = math.sin(a) * distance, -1.2 + math.cos(a) * distance
                local _, _, ground = G.probe(vehicle, { x, y, 5 }, { x, y, -6 }, 1 + 16)
                if ground == nil then
                    clear = false
                    break
                end
                for _, ty in { 2.5, -1.2, -5 } do
                    -- Stop short of the RV itself.
                    local near = { x * 0.35, ty + (y - ty) * 0.35, 1.5 }
                    if G.probe(vehicle, { x, y, ground + 2.0 }, near, 1 + 16 + 256) ~= nil then
                        clear = false
                    end
                end
            end
            if clear then
                return degrees, distance
            end
        end
    end
    return 45, 8.5
end

local function outside_shot(degrees: number, distance: number, ground: number, t: number)
    local a = math.rad(degrees + 14 * t)
    local from = { math.sin(a) * distance, -1.2 + math.cos(a) * distance, ground + 1.7 + 0.8 * t }
    G.camera(rv :: string, from, { 0, -1.0, 1.4 }, 48, t == 0)
end

-- >>> energy
-- The game calls someone "Tired" 48 hours after their last night in a bed of its own, and halves their stamina recovery. Only its
-- own script can write down that they slept; the plugin private_domicile_rest.asi (events "rv_rest:...") does it for us. Without the plugin a night in the RV is kept
-- here (in the player's saves), and the recovery set back to normal for as long as a real night would count. The longer stamina bar goes after a day.
local Energy = (function()
    local M = {}
    local SAVE_NAME = "Moochr RV Rested"
    local RESTED = 48 * 3600 -- seconds on the game's calendar
    local BOOSTED = 24 * 3600
    local until_when: { [string]: { rest: number, boost: number } } = {}
    local generation = -1
    local wait_for = 0.0
    local boosted: string? = nil -- who has the longer bar from here

    local function who_is(ped: string): string
        return if N("PED::IS_PED_MALE", "h->b", ped) == true then "jason" else "lucia"
    end

    local function store()
        if generation < 0 then
            return
        end
        local parts = { "1" }
        for _, who in { "jason", "lucia" } do
            local r = until_when[who]
            table.insert(parts, string.format("%d;%d", if r ~= nil then r.rest else 0, if r ~= nil then r.boost else 0))
        end
        pcall(vise.gameui.save_set, SAVE_NAME, generation, table.concat(parts, ";"))
    end

    -- A loaded save brings its own nights.
    local function recall()
        local ok, gen, text = pcall(vise.gameui.save_get, SAVE_NAME)
        if not ok or type(gen) ~= "number" or gen == generation then
            return
        end
        generation = gen
        until_when = {}
        boosted = nil
        local n = {}
        for part in string.gmatch(if type(text) == "string" then text else "", "[^;]+") do
            table.insert(n, tonumber(part) or 0)
        end
        if #n == 5 and n[1] == 1 then
            until_when = { jason = { rest = n[2], boost = n[3] }, lucia = { rest = n[4], boost = n[5] } }
        end
    end

    -- With private_domicile_rest.asi installed, the game itself is told that they slept, as its own bed does, so "Tired" goes.
    vise.events.on("rv_rest:done", function(answer)
        if type(answer) == "table" then
            log("rest " .. tostring(answer.who) .. ": " .. tostring(answer.result))
        end
    end)

    function M.slept(ped: string)
        G.rested(ped)
        recall()
        local now = G.calendar()
        local who = who_is(ped)
        pcall(vise.events.emit, "rv_rest:slept", { id = now * 2 + (if who == "lucia" then 1 else 0), stamp = now, who = who })
        until_when[who_is(ped)] = { rest = now + RESTED, boost = now + BOOSTED }
        if ped == G.player() then
            boosted = ped
        end
        store()
    end

    -- The bars and the game's own words for it, once the player can see them.
    function M.show()
        G.quiet(false)
        G.show_bars()
        pcall(GameUI.notice, "toast", "", "Stamina buffed " .. ENERGY, { seconds = 4 })
    end

    function M.tick(dt: number)
        wait_for -= dt
        if wait_for > 0 then
            return
        end
        wait_for = 2.0
        recall()
        local ped = G.player()
        if not G.exists(ped) then
            return
        end
        local r = until_when[who_is(ped)]
        local now = G.calendar()
        -- A calendar set back further than a night can count is another story.
        if r == nil or now >= r.rest or r.rest - now > RESTED then
            return
        end
        if G.tired(ped) then
            G.normal_recovery(ped)
            log("kept rested")
        end
        if now < r.boost then
            if boosted ~= ped then
                boosted = ped
                G.stamina_boost(ped, true)
            end
        elseif boosted == ped then
            boosted = nil
            G.stamina_boost(ped, false)
        end
    end
    return M
end)()
-- <<< energy

local function sleep_until(choice: any)
    local vehicle, ped = rv :: string, G.player()
    -- One shot inside, cut in on the same frame as the change of pose so it is never seen.
    local shot = ASLEEP[math.random(#ASLEEP)]
    G.lie(ped, vehicle, RV.bed, SLEEP_POSE)
    shoot(shot, 0, true)
    wait(shot.seconds, function(t)
        shoot(shot, t)
    end)
    fade_out(900, function()
        shoot(shot, 1)
    end)

    local start = G.minutes()
    local span = (choice.minutes - start) % 1440
    if span == 0 then
        span = 1440
    end
    G.quiet(true)
    local degrees, distance = outside_spot()
    local a = math.rad(degrees)
    local _, _, ground = G.probe(vehicle, { math.sin(a) * distance, -1.2 + math.cos(a) * distance, 5 },
        { math.sin(a) * distance, -1.2 + math.cos(a) * distance, -6 }, 1 + 16)
    local base = ground or -1.0
    outside_shot(degrees, distance, base, 0)
    wait(0.5)
    G.fade_in(900)
    wait(LAPSE_SECONDS, function(t)
        outside_shot(degrees, distance, base, t)
        -- Slow start and end, fast in the middle.
        G.set_minutes(start + span * (t * t * (3 - 2 * t)), false)
        G.drop_messages()
    end)
    fade_out(900, function()
        outside_shot(degrees, distance, base, 1)
    end)

    -- Setting the time alone never changes the date, so past midnight let the game advance the day itself.
    if start + span >= 1440 then
        G.set_minutes(start, false)
        G.advance_to(choice.fraction)
    end
    G.set_minutes(choice.minutes, true)
    G.pause_clock(false)
    local mate = partner
    Energy.slept(ped)
    if mate ~= nil and G.exists(mate) then
        Energy.slept(mate)
    end
    log("slept until " .. choice.label .. if mate ~= nil then ", both rested" else "")
    -- While the screen is black: back to the pose with the phone, which has the moves for getting up.
    G.lie(ped, vehicle, RV.bed, PHONE_POSE)
    if mate ~= nil and G.exists(mate) then
        -- The partner starts waking now, behind the close-up, so they are on their feet sooner.
        G.collide(mate)
        G.wake(mate)
    end

    -- Waking up, close on the face like the real bed.
    shoot(SHOTS.wake, 0, true)
    wait(0.6, G.drop_messages)
    G.fade_in(900)
    wait(SHOTS.wake.seconds, function(t)
        shoot(SHOTS.wake, t)
        G.drop_messages()
    end)
end

-- Walks to the bed and climbs in, seen along the bed from its foot.
-- >>> clothes
-- Night clothes: whoever lies down does it in underwear, and gets their own clothes back when they are up again. What was
-- taken off is kept in the save until it is back on, so nobody stays undressed after a crash or an interrupted night.
local Night = (function()
    local M = {}
    -- The game's own names for the layers that come off (jewellery and watches stay on).
    local LAYERS: { { number } } = {
        { 0xB7174333, 0x2530336D, 0x1D36A415, 0x3F50F104, 0xCDC8E407, 0xC18815D6 }, -- tee
        { 0x1B3E549C, 0xD0C4E8D3, 0xC4F25EB5 }, -- shirt
        { 0x690FFEE0, 0x2CAA4535, 0x332E92D8, 0x70D4BE6A, 0x0818A780, 0x7C3C43E7 }, -- sweat
        { 0xB82D0DBA, 0xAD664D61, 0x53D302D9, 0xE06D30CE, 0xECE2D351, 0x9DEBFCC2, 0x485EE834, 0x52B16A2E, 0x995B4F19, 0xAC641C9A, 0x69BE105F, 0x58FED40C }, -- coat
        { 0x1D4C528A, 0xC9A23663, 0xAED56539, 0x917311A8, 0x49C12CE0, 0xF5D208E9, 0xA0E3AB7F, 0xDAB87ACE, 0xFC364CF7 }, -- legs
        { 0xE067789F, 0xF6DA9DB6, 0x98647411 }, -- dress
        { 0xD7C6BADD, 0xC694E875, 0xF861E7CA, 0x777EC6EF, 0x2393DFC8, 0xABDEF141 }, -- shoes
        { 0x7B420F92, 0x0F8C1911, 0x6034E61E }, -- socks
        { 0x9925C067, 0x1D79B81C, 0xF9C3EB12, 0x119F1244, 0xFC12C26E, 0x6AA98185 }, -- hat
        { 0xD49A5421, 0xBE054C73, 0x1C1DD8CE, 0x7A4CDFC3, 0xBD36AE49, 0x3599A872 }, -- glasses
        { 0x7505EF42, 0xAD29236E, 0xD06BD5B2, 0xB8F8D0AE, 0x2406AF37, 0x5519B61A }, -- mask
        { 0xBCC9A791, 0xC721C2AB, 0x29972BF5 }, -- ears
        { 0xEABE0032, 0xBF41715D, 0x8947A41C }, -- gloves
    }
    -- Pieces of the game's own clothes: normal state (0x44E21C90), then the piece.
    local NIGHT = {
        m = { "0x44E21C902E5B0923" }, -- Lounge Shorts, black
        f = { "0x44E21C907C21D194", "0x44E21C905BF924F8" }, -- Square Scoop Sports Bra, black; Lounge Shorts, light grey
    }
    local LOAD_SECONDS = 3.0
    local SETTLE = 4 -- frames between two changes: made together, the last one undoes the others
    local SAVE_NAME = "Moochr RV Night Clothes"

    local held_set: number? = nil -- the set of clothes in the making; the game has few of them

    local function drop_set()
        local set = held_set
        held_set = nil
        if set ~= nil then
            try("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", set)
        end
    end

    local function worn_set(ped: string): number
        drop_set()
        local set = N("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
        held_set = set
        assert(N("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, set) == true, "clothes could not be read")
        return set
    end

    local function pieces_of(set: number): { [string]: boolean }
        local found = {}
        for i = 0, 79 do
            local id = tostring(N("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", set, i))
            if string.find(id, "^0x0+$") or #id < 18 then
                break
            end
            found[id] = true
        end
        return found
    end

    local function hash_of(id: string): number
        return tonumber(string.sub(id, -8), 16) :: number
    end

    -- The pieces that come off for the night.
    local function day_pieces(ped: string): { string }
        local found = {}
        local set = worn_set(ped)
        local before = pieces_of(set)
        for _, layer in LAYERS do
            for _, tag in layer do
                N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", set, tag)
            end
        end
        local after = pieces_of(set)
        for id in before do
            if not after[id] then
                table.insert(found, id)
            end
        end
        drop_set()
        return found
    end

    local function pause(frames: number, each: () -> ())
        for _ = 1, frames do
            next_frame()
            G.block_movement()
            each()
        end
    end

    -- Puts pieces on, then takes others off. A piece of the same layer goes by itself.
    local function dress(ped: string, on: { string }, off: { string }, each: () -> ()): boolean
        if #on > 0 then
            local set = worn_set(ped)
            for _, id in off do
                N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "i32,u32->b", set, hash_of(id))
            end
            local all = true
            for _, id in on do
                all = N("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", set, id) == true and all
            end
            local look = nil
            if all and N("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", set) == true then
                local t = 0.0
                while look == nil and t < LOAD_SECONDS do
                    t += next_frame()
                    G.block_movement()
                    each()
                    local ready = N("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", set)
                    if t > 0.1 and N("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", ready) == true then
                        look = ready
                    end
                end
            end
            local done = look ~= nil and N("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, look, true) == true
            if done then
                pause(SETTLE, each)
            end
            drop_set()
            if not done then
                return false
            end
        end
        for _, id in off do
            N("PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, hash_of(id))
            pause(SETTLE, each)
        end
        return true
    end

    -- What was taken off, by character ("m", "f").
    local function kept(): { [string]: { string } }
        local all = {}
        local ok, _, text = pcall(vise.gameui.save_get, SAVE_NAME)
        if ok and type(text) == "string" then
            for who, ids in string.gmatch(text, "([mf]) ([%x+]+)") do
                all[who] = {}
                for id in string.gmatch(ids, "%x+") do
                    table.insert(all[who], "0x" .. id)
                end
            end
        end
        return all
    end

    local function keep(who: string, ids: { string }?): boolean
        local all = kept()
        all[who] = ids
        local lines = {}
        for key, list in all do
            local short = {}
            for i, id in list do
                short[i] = string.sub(id, 3)
            end
            table.insert(lines, key .. " " .. table.concat(short, "+"))
        end
        local ok, generation = pcall(vise.gameui.save_get, SAVE_NAME)
        if not ok or type(generation) ~= "number" then
            return false
        end
        local saved, done = pcall(vise.gameui.save_set, SAVE_NAME, generation, table.concat(lines, ";"))
        return saved and done ~= false and done ~= nil
    end

    local function who_is(ped: string): string
        return if G.male(ped) then "m" else "f"
    end

    local function without(list: { string }, others: { string }): { string }
        local left = {}
        for _, id in list do
            if table.find(others, id) == nil then
                table.insert(left, id)
            end
        end
        return left
    end

    -- A problem with the clothes never stops the night.
    local function safely(what: string, change: () -> ())
        local ok, why = pcall(change)
        drop_set()
        if not ok then
            if why == STOPPED then
                error(STOPPED, 0)
            end
            log(what .. ": " .. tostring(why))
        end
    end

    -- `each` runs every frame meanwhile (the shot in view).
    function M.undress(ped: string, each: () -> ())
        safely("undressing", function()
            local who = who_is(ped)
            if kept()[who] ~= nil then
                return -- still in their night clothes
            end
            local night = NIGHT[who]
            local day = day_pieces(ped)
            if #without(day, night) == 0 then
                return
            end
            if not keep(who, day) then
                log("the clothes could not be noted, so they stay on")
                return
            end
            if dress(ped, without(night, day), without(day, night), each) then
                log(string.format("undressed for the night (%s, %d pieces)", who, #day))
            else
                keep(who, nil)
                log("the night clothes would not go on")
            end
        end)
    end

    function M.dress(ped: string, each: () -> ())
        safely("dressing", function()
            local who = who_is(ped)
            local day = kept()[who]
            if day == nil then
                return
            end
            local now, night = day_pieces(ped), NIGHT[who]
            local undressed = false
            for _, id in without(night, day) do
                undressed = undressed or table.find(now, id) ~= nil
            end
            if undressed then
                if not dress(ped, without(day, now), without(night, day), each) then
                    log("their clothes would not go on, trying again later")
                    return
                end
                log(string.format("dressed again (%s, %d pieces)", who, #day))
            end
            keep(who, nil) -- also when they already changed some other way
        end)
    end

    -- True when this character's own clothes are waiting for them.
    function M.waiting(ped: string): boolean
        return kept()[who_is(ped)] ~= nil
    end

    return M
end)()
-- <<< clothes

local function climb_in(ped: string, mate: string?)
    local vehicle = rv :: string
    in_bed = true
    local spot = RV.bed
    shoot(SHOTS.climb, 0, true)
    -- Undressing, both of them out of this shot.
    local function still()
        shoot(SHOTS.climb, 0)
    end
    Night.undress(ped, still)
    if mate ~= nil and G.exists(mate) then
        Night.undress(mate, still)
    end
    local held_before = G.props(ped)
    G.pose(ped, vehicle, spot, PHONE_POSE, math.pi / 2, true, true)
    local t, settled = 0.0, 0.0
    -- Lying still for 0.8 s ends it, or the phone showing up, which can take a little longer: the cut to the menu shot
    -- then hides it popping into the hand.
    while t < 11 and settled < 4 do
        local dt = next_frame()
        t += dt
        G.block_movement()
        if t > 0.5 and G.new_prop(ped, held_before) then
            log(string.format("phone in hand after %.1f s (lying still for %.1f s)", t, settled))
            return
        end
        shoot(SHOTS.climb, math.min(t / SHOTS.climb.seconds, 1))
        local x, y, z = G.offset(vehicle, ped)
        local there = math.abs(x - spot[1]) < 0.06 and math.abs(y - spot[2]) < 0.06 and math.abs(z - spot[3]) < 0.2
        settled = if there then settled + dt else 0.0
    end
    if settled < 0.8 then
        log("getting into bed did not finish, placing the player there")
    else
        log("no phone in hand")
    end
end

-- The partner gets up first, out of the frame; then the player sits up, swings the legs out and stands, all of it seen
-- from up the aisle. The getting-up moves leave people standing a little in the air, so the cut to the game camera (in
-- first person) puts them on the floor, facing the front.
local function climb_out(ped: string, partner_woken: boolean)
    local vehicle = rv :: string
    local shot = SHOTS.climb
    shoot(shot, 0, true)
    local mate = partner
    if mate ~= nil and G.exists(mate) and G.posed(mate) then
        if not partner_woken then
            G.collide(mate)
            G.wake(mate)
        end
        -- Waking from sleep takes a few seconds of stirring; then they sit up, stand and step out of the frame.
        local t, up = 0.0, 0.0
        while t < 6.5 and up < 0.5 do
            local dt = next_frame()
            t += dt
            G.block_movement()
            shoot(shot, math.min(t / 6.5, 1))
            local _, _, z = G.offset(vehicle, mate)
            up = if t > 0.5 and (not G.posed(mate) or z > 1.0) then up + dt else 0.0
        end
        -- On the cut: the partner to their spot at the front, the view to the player.
        shot = SHOTS.getup
        shoot(shot, 0, true)
        partner_stands()
    end
    if shot ~= SHOTS.getup then
        shot = SHOTS.getup
        shoot(shot, 0, true)
    end
    -- Also when they were on their feet already. They are out of this shot.
    if mate ~= nil and G.exists(mate) then
        Night.dress(mate, function()
            shoot(shot, 0)
        end)
    end
    G.collide(ped)
    G.wake(ped)
    -- The game camera turns into first person meanwhile, behind the shot.
    inside_view()
    local t, still_for, up = 0.0, 0.0, false
    local lx, ly = G.offset(vehicle, ped)
    while t < 9 do
        local dt = next_frame()
        t += dt
        G.block_movement()
        shoot(shot, math.min(t / shot.seconds, 1))
        local x, y = G.offset(vehicle, ped)
        local moved = math.abs(x - lx) + math.abs(y - ly)
        lx, ly = x, y
        -- Done once off the pose and no longer stepping.
        still_for = if t > 1 and not G.posed(ped) and moved < 0.01 then still_for + dt else 0.0
        if still_for > 0.3 then
            up = true
            break
        end
    end
    if up then
        G.place(ped, vehicle, { math.clamp(lx, -0.3, 0.5), math.max(ly, -3.9), RV.floor + 1.0 }, 0)
    else
        log("getting up did not finish, standing the player by the bed")
        G.place(ped, vehicle, RV.by_bed, 0)
    end
    G.camera_behind()
    next_frame()
    next_frame()
    end_shot()
end

local function bed()
    local vehicle, ped = rv :: string, G.player()
    hold_rv(vehicle)
    -- Someone who came up to the RV later may still join.
    local mate = partner or G.partner(vehicle)
    partner = mate
    G.pause_clock(true)
    climb_in(ped, mate)
    -- Anyone put in place now is hidden by the cut to the menu shot on the same frame.
    if not G.posed(ped) then
        G.lie(ped, vehicle, RV.bed, PHONE_POSE)
    end
    menu_time, menu_view = 0.0, SHOTS.menu
    menu_shot(0, true)
    if mate ~= nil and G.exists(mate) then
        G.clear(mate)
        -- Straight to sleep: partners stand up if they change pose.
        G.lie(mate, vehicle, RV.bed_partner, SLEEP_POSE)
        log("partner is in bed too")
    end
    wait(0.5, function()
        menu_shot(frame_dt)
    end)
    if not G.posed(ped) then
        reset("the lying pose did not start")
        return
    end

    local slept = false
    while not slept do
        -- No phone here: the game puts its phone away for anyone lying down (the pose keeps one in the hand).
        local first = choose({ "Sleep", "Get up" })
        if first == 1 then
            while true do
                local picked = choose({ "Alarm", ENERGY .. "Sleep until " .. WAKE[wake].label, "Back" })
                if picked == 1 then
                    wake = wake % #WAKE + 1
                elseif picked == 2 then
                    sleep_until(WAKE[wake])
                    slept = true
                    break
                else
                    break
                end
            end
        else
            break
        end
    end
    G.pause_clock(false)
    climb_out(ped, slept)
    in_bed = false
    if slept then
        Energy.show()
    end
    -- In the player's own view.
    Night.dress(ped, function() end)
end

local function bench_taken(vehicle: string, bench: number): boolean
    local mate = partner
    if mate == nil or not G.exists(mate) then
        return false
    end
    if (hangout == bench and hang_phase == "posed") or (hang_next == bench and hang_phase ~= "posed") then
        return true
    end
    local x, y = G.offset(vehicle, mate)
    return x < -0.4 and math.abs(y - HANGOUTS[bench].at[2]) < 0.6
end

-- The phone at the table. The game shows its phone to nobody in a pose, and there it takes no Select or Exit either. So while
-- it is out they are in no pose, held still in the seat with the eyes at sitting height; in first person, as the game always
-- shows its phone in here, only the hand and the phone are seen.
local EYES_SEATED = 0.62

-- Until they get up. "Get up" goes away while the phone is out: both are on A.
local function at_table(vehicle: string, ped: string, h: any)
    local id: number? = nil
    local mate_in = 0.0
    local since, shut, asked = 0.0, 0.0, 0 -- seconds since the phone came out and since it closed; times asked for again
    local steady = false -- it is out to stay
    while true do
        if id == nil and held_seat == nil then
            local new, why = vise.gameui.group("", { "Get up" })
            if type(new) ~= "number" then
                log("menu failed: " .. tostring(why))
                return
            end
            id, menu = new, new
        end
        local dt = next_frame()
        G.block_movement()
        mate_in -= dt
        if mate_in <= 0 then
            mate_in = 0.5
            partner_idle(0.5) -- or the game walks them off
        end
        inside_view(dt)
        if held_seat ~= nil then
            G.set_first_person(true)
            since += dt
            shut = if G.phone_out() then 0.0 else shut + dt
            steady = steady or (shut == 0 and since > 0.8)
            if shut > 0.3 and not steady and asked < 2 then
                -- Leaving the pose shut it: out again.
                asked += 1
                shut = -0.5
                G.press_phone()
            elseif shut > 0.3 then
                let_go()
                G.pose(ped, vehicle, h.at, TABLE_POSE, h.turn, true)
                G.camera_behind()
                view_time = 0.0
            end
        elseif G.phone_out() then
            close_menu()
            id = nil
            unfollow()
            since, shut, asked, steady = 0.0, 0.0, 0, false
            held_seat = ped
            G.ghost(ped, vehicle)
            G.freeze(ped, true)
            G.place(ped, vehicle, { h.at[1], h.at[2], EYES_SEATED }, h.turn)
            G.camera_behind()
        else
            follow(dt)
            local chosen, reason = vise.gameui.group_poll(id :: number)
            if (type(chosen) == "number" and chosen >= 1) or (chosen == false and reason == "not_found") then
                menu = nil
                return
            end
        end
    end
end

-- The table: sits on this bench, or the other one if the partner has it, in the player's own view, until they get up.
-- Sitting down and getting up are cuts (walking onto the benches fails).
local function table_time(bench: number)
    local vehicle, ped = rv :: string, G.player()
    hold_rv(vehicle)
    if bench_taken(vehicle, bench) then
        bench = 5 - bench
    end
    local h = HANGOUTS[bench]
    -- The game now and then ignores the first asking.
    local tries = 0
    while tries < 5 and not G.posed(ped) do
        tries += 1
        G.clear(ped)
        next_frame()
        G.place(ped, vehicle, { h.at[1], h.at[2], h.at[3] + 1.0 }, h.turn)
        next_frame()
        G.pose(ped, vehicle, h.at, TABLE_POSE, h.turn, true)
        local t = 0.0
        while t < 0.4 and not G.posed(ped) do
            t += next_frame()
            G.block_movement()
        end
    end
    if G.posed(ped) then
        log(string.format("at the table, bench %d, try %d", bench, tries))
        G.camera_behind() -- only now does it look over the table, not at the wall
        at_table(vehicle, ped, h)
    else
        log("sitting down failed")
    end
    local from = h.from :: Vec
    G.place(ped, vehicle, { 0.05, from[2], RV.floor + 1.0 }, math.pi / 2)
    G.camera_behind()
end

local function start(sequence: () -> ())
    close_room()
    clear_prompts()
    held = 0.0
    y_time, y_spent = 0.0, true -- Y must be let go before it counts again
    view_time = 0.0
    job = sequence
    if not scene_block and disarmed ~= nil and G.exists(disarmed) then
        G.weapons(disarmed, false)
        scene_block = true
    end
end

-- ---------------------------------------------------------------- every frame

local clothes_in = 5.0 -- until the next look for someone left in their night clothes

local function idle(dt: number)
    local ped = G.player()
    if not G.exists(ped) or not G.faded_in() then
        clear_prompts()
        return
    end
    scan_in -= dt
    if scan_in <= 0 then
        scan_in = 0.5
        local found = G.find_rv(ped)
        if not frozen then
            if found ~= rv then
                clear_prompts()
            end
            rv = found
        elseif found == nil then
            partner_leaves(false)
            release_rv() -- the player got far away from a held RV
        else
            partner_idle(0.5)
        end
    end
    keep_fitted(rv, dt)
    clothes_in -= dt
    if clothes_in <= 0 then
        clothes_in = 5.0
        local mate = G.companion()
        for _, person in if mate ~= nil then { ped, mate } else { ped } do
            local ok, waiting = pcall(Night.waiting, person)
            if ok and waiting and not G.posed(person) then
                clothes_in = 60.0 -- should it not work, not again right away: it takes the controls for a moment
                start(function()
                    Night.dress(person, function() end)
                    if not Night.waiting(person) then
                        clothes_in = 1.0 -- on to the other one
                    end
                end)
                return
            end
        end
    end
    local vehicle = rv
    if vehicle == nil or not G.exists(vehicle) or not G.calm(ped) then
        clear_prompts()
        unfollow()
        if frozen and vehicle ~= nil and not is_inside(vehicle, ped) then
            partner_leaves(false)
            release_rv()
        end
        return
    end

    -- Driver's seat: hold the exit button to go to the back. A tap stays the game's own exit.
    local driving = G.in_rv_seat(ped, vehicle)
    if driving or (was_driving and held > 0) then
        clear_prompts()
        partner_leaves(true)
        release_rv()
        outside_view()
        was_driving = true
        local pressed = G.exit_held()
        refused = refused and pressed
        still = if G.parked(vehicle) and not G.pedals() then still + dt else 0.0
        if still >= STILL_SECONDS and pressed then
            held += dt
            if held >= HOLD_SECONDS and not refused then
                if not level_enough(vehicle) then
                    refused = true
                    return
                end
                was_driving = false
                G.clear(ped)
                start(climb_back)
            end
        else
            held = 0.0
        end
        return
    end
    was_driving = false
    held = 0.0
    still = 0.0

    if G.in_vehicle(ped) or not G.parked(vehicle) then
        clear_prompts()
        return
    end

    local act: string? = nil -- what the player asked for this frame
    if is_inside(vehicle, ped) then
        if frozen then
            local before = inside_ped
            if before ~= nil and before ~= ped then
                -- Switched character: the one left behind becomes the one who waits.
                log("the player switched character")
                inside_ped = ped
                G.no_crouch(ped, true)
                G.wake(ped) -- off the partner's pose or walk, with the pose's own moves
                if before ~= partner then
                    partner = before
                    partner_tries = 0
                    -- They wait right where they stood, until they feel like moving.
                    local x, y = G.offset(vehicle, before)
                    partner_stands({ x, y, RV.floor }, G.turn(vehicle, before))
                end
            end
        end
        if inside_ped ~= ped then
            inside_ped = ped
            G.no_crouch(ped, true)
        end
        weapons_away(ped)
        if scene_block then
            scene_block = false
            G.weapons(ped, true)
        end
        inside_view(dt)
        follow(dt)
        hold_rv(vehicle) -- already so, unless the script was loaded with someone inside
        local keys = { "bed", "out", "coffee", "sink", "apple" }
        for bench = 2, 3 do
            if not bench_taken(vehicle, bench) then
                table.insert(keys, "sit" .. bench)
            end
        end
        if G.seat_free(vehicle, -1) then
            table.insert(keys, "seat")
        end
        local wanted = reachable(vehicle, ped, keys)
        keep_room(vehicle, ped)
        reach_through(vehicle, ped, wanted, dt)
        if wanted ~= nil and SPOTS[wanted].text == "" then -- the game shows its own
            wanted = nil
        end
        show_prompt(wanted)
        -- A tap of Y uses the prompt in reach; held it is the game's own. Not while the character wheel is open: the first-person
        -- mod puts its own Y there.
        if G.wheel_held() then
            y_time, y_spent = 0.0, true
        elseif G.y_down() then
            y_time += dt
        else
            if not y_spent and y_time > 0 and y_time < TAP_SECONDS then
                act = wanted
            end
            y_time, y_spent = 0.0, false
        end
    else
        if frozen then
            partner_leaves(false)
            release_rv()
        end
        if inside_ped ~= nil then
            inside_ped = nil
            G.no_crouch(ped, false)
        end
        outside_view()
        weapons_back()
        y_time, y_spent = 0.0, true
        local wanted = nil
        if not G.locked(vehicle) and G.offset(vehicle, ped) > 1.2 then
            wanted = reachable(vehicle, ped, { "enter" })
        end
        show_prompt(wanted)
        -- Y in reach of the latch is ours; elsewhere it stays the game's own.
        if wanted ~= nil and not G.wheel_held() and G.take_enter() then
            act = "enter"
        end
    end

    if act ~= nil then
        log("pressed " .. act)
        G.clear(ped)
        if (act == "enter" or act == "bed") and not level_enough(vehicle) then
            return
        end
        if act == "enter" then
            weapons_away(ped)
            start(come_in)
        elseif act == "out" then
            start(go_out)
        elseif act == "seat" then
            start(take_wheel)
        elseif act == "sit2" or act == "sit3" then
            start(function()
                table_time(if act == "sit2" then 2 else 3)
            end)
        else
            start(bed)
        end
    end
end

local function fail(why: string)
    reset(why)
    release_rv()
end

-- Lights on inside at night, while the RV is held (someone is in it). Held means frozen, so the places are worked out
-- once, and the clock is read once a second.
local lit_at: { { number } }? = nil
local night_in = 0.0
local is_night = false

-- >>> rental
-- "Paradise RVs", after the RV park in the game: the RV rental app on the phone. Pays once from the bank and drops the RV off on a road nearby. It is the player's
-- until it is wrecked, left alone for 12 hours on the game's clock, or left more than 2 km behind. Kept in the player's saves.
-- How the screen gets onto the phone, and the letter pictures, come from OberDriver (c) 2026 armaku, MIT licence;
-- the letters are Inter, SIL Open Font License. Both licences are in private_domicile/.
local Rental = (function()
    local M = {}

    -- Rules -----------------------------------------------------------------------------------------------------------
    local PRICE = 1400
    local MOVE_FEE = 60 -- "Bring it here"
    local NEAR = 100.0 -- metres: too close to be worth bringing
    local WITH_IT = 50.0 -- metres: this close is not leaving it alone
    local ALONE = 720 -- game minutes left alone until it is picked up
    local WARN_ALONE = 540
    local AREA = 2000.0 -- metres from the RV
    local WARN_AREA = 1600.0
    local DAY = 1440 -- game minutes
    local SEEN_FROM = 180.0 -- metres: the RV is put back where it stood once the player is this close
    local CLEAR_OF = 8.0 -- metres: but never on top of the player
    local BANK = 0x545AA73A
    local MODEL = "0x071F190F26C024CC"
    local NAME = "Paradise RVs"
    local SENDER = "Paradise RV Park" -- of the phone notifications
    local RETURNED = "Returned. Thanks for staying!"
    local SAVE_NAME = "Moochr RV Rental" -- the app's old name; a new one would lose the rental in the saves

    type Place = { x: number, y: number, z: number, h: number }
    type Job = { phase: string, t: number, spot: Place, pay: number, had: { [string]: boolean }, use: string? }
    local rental: { alone: number, at: Place }? = nil -- alone: game minutes since someone was with it
    local van: string? = nil
    local leaving: string? = nil -- a returned RV that waits to be out of sight
    local spare: string? = nil -- a returned RV, put away
    local shut_in: boolean? = false -- the returned RV is locked; nil once it was broken into
    local STARS = 2 -- the wanted level for that
    local job: Job? = nil
    local generation = -1
    local row = 1
    local rows_rented: boolean? = nil -- what the rows were for
    local armed = false -- "Return it" was pressed once
    local note, note_left = "", 0.0
    local clock = 0.0
    local say: (string, string) -> () = function() end
    local icon_key: any = nil -- the app's icon, once loaded

    local function N(name: string, sig: string, ...: any): ...any
        return vise.native.call(name, sig, ...)
    end
    local function try(name: string, sig: string, ...: any): (boolean, ...any)
        return pcall(vise.native.call, name, sig, ...)
    end
    local function log(text: string)
        vise.log("paradise_rv: " .. text)
    end
    local function tell(text: string)
        note, note_left = text, 6.0
        log(text)
    end

    -- News from the rental firm: the game's own phone notification, lower right, with its sound and a short buzz. The left
    -- notice where this VISE has none.
    local texts: { string } = {}
    local phone_away = 0.0 -- seconds since the phone was put away
    local function text_me(body: string)
        table.insert(texts, body)
    end
    -- The game shows none while the phone is in the hand, so they wait for it to be put away; two never overlap.
    local function send_texts(dt: number)
        local ok, out = pcall(vise.gameui.phone.is_open)
        phone_away = if ok and out == true then 0.0 else math.min(phone_away + dt, 1.0)
        if #texts == 0 or phone_away < 1.0 then
            return
        end
        phone_away = -5.0
        local body = table.remove(texts, 1) :: string
        local function c(s: string): buffer
            local b = buffer.create(#s + 1)
            buffer.writestring(b, 0, s)
            return b
        end
        local ok, id = pcall(vise.native.call, "VISE::_PHONE_NOTIFY", "u32,buf,buf,buf,u32,u64,u32->u32",
            vise.joaat("paradise_rvs"), c(SENDER), c(SENDER), c(body), 0, icon_key or 0, 9000)
        if ok and type(id) == "number" and id > 0 then
            pcall(vise.native.call, "VISE::_PHONE_PLAY_SOUND", "u32->b", 0x175D347A)
            pcall(vise.native.call, "PAD::SET_CONTROL_SHAKE", "i32,i32,i32->", 0, 180, 120)
        else
            say(SENDER, body)
        end
        log("texted: " .. body)
    end

    -- The game --------------------------------------------------------------------------------------------------------
    local function exists(e: string?): boolean
        return e ~= nil and vise.native.handle_valid(e) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", e) == true
    end
    local function player(): string
        return N("PLAYER::PLAYER_PED_ID", "->h")
    end
    local function place_of(e: string): Place
        local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
        return { x = x, y = y, z = z, h = N("ENTITY::GET_ENTITY_HEADING", "h->f32", e) }
    end
    local function apart(a: Place, b: Place): number
        return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
    end
    local function inside(ped: string, e: string): boolean
        local p = place_of(ped)
        local x, y, z = N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", e, p.x, p.y, p.z)
        return math.abs(x) < 1.9 and y > -6.5 and y < 4.1 and z > -0.5 and z < 3
    end
    -- What the bank holds; -1 while the game cannot say.
    local function bank(change: number): number
        local ok, balance = try("VISE::_ADD_CASH", "u32,i64->i64", BANK, change)
        return if ok and type(balance) == "number" then balance else -1
    end
    -- Takes this much, or nothing.
    local function pay(amount: number): boolean
        local held = bank(0)
        if held < amount then
            return false
        end
        local after = bank(-amount)
        log(string.format("paid %d, bank %d", amount, after))
        -- Money goes on the right, plain, the way the game shows cash changes.
        local s = tostring(math.floor(amount))
        local count = 1
        while count > 0 do
            s, count = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
        end
        pcall(GameUI.notice, "toast", "", "-$" .. s, { seconds = 4 })
        return after == held - amount
    end
    -- The game takes back no vehicle made this way (deleting does nothing), so a returned RV waits under the map, and the
    -- next rental gets that one.
    local function put_away(e: string)
        local p = place_of(e)
        try("ENTITY::SET_ENTITY_VISIBLE", "h,b,b->", e, false, false)
        try("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", e, false, false, false)
        try("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
        try("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, p.x, p.y, -150, false, false, false, 0.0)
    end
    local function bring_out(e: string, p: Place)
        try("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, p.x, p.y, p.z + 0.9, false, false, false, 0.0)
        try("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", e, 0, 0, p.h, 2, true)
        try("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", e, true, true, false)
        try("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
        try("ENTITY::SET_ENTITY_VISIBLE", "h,b,b->", e, true, false)
        try("VEHICLE::SET_VEHICLE_FIXED", "h->", e)
    end
    local function moochers(p: Place, radius: number): { string }
        local found = {}
        local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
        N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", p.x, p.y, p.z, radius, set, 2)
        for i = 0, math.min(N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set), 60) - 1 do
            local e = N("MISC::_GET_ENTITY_FROM_ITEM", "i32->h", N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set))
            if vise.native.handle_valid(e) and tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", e)) == MODEL then
                table.insert(found, e)
            end
        end
        N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
        return found
    end
    -- Anything standing (or driving) there already.
    local function taken(p: Place): boolean
        local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
        N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", p.x, p.y, p.z, 7.0, set, 2)
        local n = N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set)
        N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
        return n > 0
    end
    -- The side of the road next to this point of it.
    local function roadside(p: Place): Place
        local side = buffer.create(32)
        -- Not _GET_POSITION_BY_SIDE_OF_ROAD_USING_HEADING: calling that one crashed the game (2026-12-21).
        local ok, there = try("PATH::GET_POSITION_BY_SIDE_OF_ROAD", "v3,i32,buf->b", p.x, p.y, p.z, 0, side)
        if ok and there == true then
            local s = { x = buffer.readf32(side, 0), y = buffer.readf32(side, 4), z = buffer.readf32(side, 8), h = p.h }
            if apart(s, p) < 14 then
                return s
            end
        end
        return p
    end
    -- The nearest free bit of road that is not right on top of the player; with a car in it only if there is no other.
    -- The game's search only looks 25 m around a point.
    local function drop_off(from: Place): Place?
        local best, best_far = nil, math.huge
        local second, second_far = nil, math.huge
        local out, turn = buffer.create(32), buffer.create(16)
        for _, ring in { 30, 55, 90, 140 } do
            for i = 0, 7 do
                local a = i / 8 * 2 * math.pi
                local ok, there = try("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,buf,buf,i32->b",
                    from.x + ring * math.cos(a), from.y + ring * math.sin(a), from.z, out, turn, 1)
                if ok and there == true then
                    local p = { x = buffer.readf32(out, 0), y = buffer.readf32(out, 4), z = buffer.readf32(out, 8),
                        h = buffer.readf32(turn, 0) }
                    local far = apart(p, from)
                    if far > 18 and far < best_far and #moochers(p, 12) == 0 then
                        local s = roadside(p)
                        if not taken(s) then
                            best, best_far = s, far
                        elseif far < second_far then
                            second, second_far = s, far
                        end
                    end
                end
            end
            if best ~= nil then
                break
            end
        end
        return best or second
    end

    -- Saving ----------------------------------------------------------------------------------------------------------
    local function store()
        local g = vise.gameui
        if g == nil or g.save_set == nil or generation < 0 then
            return
        end
        local r = rental
        local text = if r == nil then "2"
            else string.format("2;%d;%.2f;%.2f;%.2f;%.3f", math.floor(r.alone), r.at.x, r.at.y, r.at.z, r.at.h)
        pcall(g.save_set, SAVE_NAME, generation, text)
    end

    -- A loaded save brings its own rental.
    local function recall()
        local g = vise.gameui
        if g == nil or g.save_get == nil then
            return
        end
        local ok, gen, text = pcall(g.save_get, SAVE_NAME)
        if not ok or type(gen) ~= "number" or gen == generation then
            return
        end
        generation = gen
        rental, van, job, leaving, spare = nil, nil, nil, nil, nil
        if type(text) == "string" then
            local n = {}
            for part in string.gmatch(text, "[^;]+") do
                table.insert(n, tonumber(part) or 0)
            end
            -- Version 1 was paid by the day; one still running then goes on under the new rules.
            if #n == 6 and (n[1] == 2 or (n[1] == 1 and n[2] > 0)) then
                rental = { alone = if n[1] == 2 then n[2] else 0, at = { x = n[3], y = n[4], z = n[5], h = n[6] } }
                log("rental from the save")
            end
        end
    end

    -- The rental ------------------------------------------------------------------------------------------------------
    local function time_words(minutes: number): string
        local h = math.ceil(minutes / 60)
        return if h > 1 then string.format("%d h", h) else string.format("%d min", math.max(math.ceil(minutes), 0))
    end
    local function money(n: number): string
        local s = tostring(math.floor(n))
        local count = 1
        while count > 0 do
            s, count = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
        end
        return "$" .. s
    end

    local function finish(why: string)
        leaving, shut_in = van, false
        rental, van, armed = nil, nil, false
        store()
        log("rental over: " .. why)
    end

    local function order(spot: Place, price: number)
        local had = {}
        for _, e in moochers(spot, 40) do
            had[e] = true
        end
        -- The one that is out there already, or one put away earlier, before making another.
        local use = nil
        for _, e in { van or "", leaving or "", spare or "" } do
            if use == nil and e ~= "" and exists(e) and N("ENTITY::IS_ENTITY_DEAD", "h->b", e) ~= true then
                use = e
            end
        end
        N("STREAMING::REQUEST_MODEL", "u64->", MODEL)
        job = { phase = if use ~= nil then "use" else "load", t = 0, spot = spot, pay = price, had = had, use = use }
    end

    local function send_for(price: number)
        if job ~= nil then
            return
        end
        local me = place_of(player())
        local held = bank(0)
        if held < 0 then
            tell("BuckMe isn't answering. Try again.")
            return
        elseif held < price then
            tell("Not enough money in BuckMe.")
            return
        end
        local spot = drop_off(me)
        if spot == nil then
            tell("No road close enough to drop it off.")
            return
        end
        order(spot, price)
        log(string.format("drop-off %.0f m away", apart(spot, me)))
    end

    local function arrived(e: string, j: Job)
        try("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,f32->b", e, 5.0)
        try("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, 1)
        shut_in = false
        if e == leaving then
            leaving = nil
        elseif e == spare then
            spare = nil
        end
        van = e
        local r = rental
        if r == nil then
            rental = { alone = 0, at = place_of(e) }
        else
            r.at = place_of(e)
        end
        store()
        if j.pay > 0 then
            text_me("Your Moocher is parked nearby. It's marked on the map.")
        end
        log("the RV is here")
    end

    -- Money goes only once the RV is really there.
    local function work(dt: number)
        local j = job
        if j == nil then
            return
        end
        j.t += dt
        local function over(text: string?)
            try("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", MODEL)
            job = nil
            if text ~= nil then
                tell(text)
            end
        end
        if j.t > 12 then
            over("The driver didn't make it. Nothing was charged.")
        elseif j.phase == "load" then
            if N("STREAMING::HAS_MODEL_LOADED", "u64->b", MODEL) then
                local ok, taken = try("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", MODEL, j.spot.x, j.spot.y, j.spot.z + 0.9, j.spot.h)
                if not ok or taken == -1 then
                    over("No Moocher free right now. Nothing was charged.")
                elseif taken == 1 then
                    j.phase = "find"
                end
            end
        elseif j.phase == "use" then
            -- A moment for the button to say so.
            local e = j.use
            if e == nil or not exists(e) then
                j.phase, j.use = "load", nil
            elseif j.t > 1.0 then
                if j.pay > 0 and not pay(j.pay) then
                    over("The payment didn't go through.")
                    return
                end
                bring_out(e, j.spot)
                arrived(e, j)
                over(nil)
            end
        else
            for _, e in moochers(j.spot, 15) do
                if not j.had[e] then
                    if j.pay > 0 and not pay(j.pay) then
                        leaving = e
                        over("The payment didn't go through.")
                        return
                    end
                    arrived(e, j)
                    over(nil)
                    return
                end
            end
        end
    end

    local last_minute: number? = nil
    local who: string? = nil
    local been_near = false -- this character was in the area; one who starts out far away has not left it
    local warned_area = false
    local function check_rules(ped: string, me: Place)
        local now = N("CLOCK::GET_CLOCK_HOURS", "->i32") * 60 + N("CLOCK::GET_CLOCK_MINUTES", "->i32")
        local passed = if last_minute ~= nil then (now - last_minute) % DAY else 0
        last_minute = now
        local r = rental
        if ped ~= who or r == nil then
            who, been_near, warned_area = ped, false, false
        end
        if r == nil then
            return
        end
        local far = apart(me, if van ~= nil and exists(van) then place_of(van) else r.at)
        if far < WITH_IT then
            r.alone = 0
        elseif passed > 0 and passed <= DAY - 60 then -- a clock set back a little is not a day gone by
            local before = r.alone
            r.alone += passed
            if r.alone >= ALONE then
                text_me("You left the Moocher alone for 12 hours. We picked it up.")
                finish("left alone")
                return
            elseif before < WARN_ALONE and r.alone >= WARN_ALONE then
                text_me("Not using the Moocher? We pick it up in " .. time_words(ALONE - r.alone) .. ".")
            end
        end
        if far < WARN_AREA then
            been_near = true
            warned_area = warned_area and far > WARN_AREA - 200
        elseif been_near and far > AREA then
            text_me("You left the area. We picked up the Moocher.")
            finish("left the area")
        elseif been_near and not warned_area then
            warned_area = true
            text_me("You're leaving the Moocher behind. Past 2 km we pick it up.")
        end
    end

    local blip: number? = nil
    local function keep_blip()
        local r = rental
        if r == nil then
            if blip ~= nil then
                pcall(GameUI.remove_blip, blip)
                blip = nil
            end
        elseif van ~= nil and exists(van) and inside(player(), van) then
            if blip ~= nil then -- they are in it: no need to find it
                pcall(GameUI.remove_blip, blip)
                blip = nil
            end
        elseif blip == nil then
            local ok, id = pcall(GameUI.blip, { coords = { x = r.at.x, y = r.at.y, z = r.at.z },
                style = vise.joaat("BLIP_STYLE_SAFEHOUSE"), text = "Moocher (rental)" })
            blip = if ok and type(id) == "number" then id else nil
        else
            try("MAP::SET_BLIP_COORDS", "i32,v3->b", blip, r.at.x, r.at.y, r.at.z)
        end
    end

    -- A returned RV is locked the way parked cars are (the game offers its own slim jim and smashed window), as soon as
    -- nobody is in it. Whoever opens it then is stealing it, and the police know at once.
    local LOCKED = 7
    local reported = false -- the police know the stolen RV
    local panes = 0 -- front windows that were whole when it was locked
    local function whole(e: string): number
        local n = 0
        for i = 0, 1 do
            local ok, fine = try("VEHICLE::IS_VEHICLE_WINDOW_INTACT", "h,i32->b", e, i)
            n += if ok and fine == false then 0 else 1
        end
        return n
    end
    local function guard(ped: string, e: string)
        if not exists(e) or N("ENTITY::IS_ENTITY_DEAD", "h->b", e) == true then
            return
        end
        local seated = N("PED::IS_PED_IN_VEHICLE", "h,h,b,b,b->b", ped, e, false, false, false) == true
        if shut_in == false then
            if not seated and not inside(ped, e) then
                try("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", e, false, true, false)
                try("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, LOCKED)
                shut_in, panes, reported = true, whole(e), false
            end
        elseif shut_in == true
            and (seated or whole(e) < panes or N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", "h->i32", e) ~= LOCKED) then
            shut_in = nil -- once
            local wanted = N("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped)
            if type(wanted) == "number" and wanted < STARS then
                try("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", ped, STARS)
            end
            text_me("Someone broke into our Moocher. We've called the police.")
            log("the returned RV was broken into")
        elseif shut_in == nil and seated and not reported then
            -- The police learn which vehicle it is (the car icon under the stars) only from stars given at the wheel.
            reported = true
            local wanted = N("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped)
            if type(wanted) == "number" and wanted > 0 then
                try("PLAYER::CLEAR_PLAYER_WANTED_LEVEL", "h->", ped)
                try("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", ped, wanted)
                log("the police are looking for the RV")
            end
        end
    end

    -- Twice a second.
    local function look_after()
        recall()
        local ped = player()
        local me = place_of(ped)
        check_rules(ped, me)
        local gone = leaving
        if gone ~= nil then
            guard(ped, gone)
            if not exists(gone) then
                leaving = nil
            elseif not inside(ped, gone) then
                local far = apart(me, place_of(gone))
                if far > 70 or (far > 25 and N("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", gone) ~= true) then
                    put_away(gone)
                    spare, leaving = gone, nil
                    log("the old RV was taken away")
                end
            end
        end
        local r = rental
        if r ~= nil and job == nil then
            if van ~= nil and exists(van) then
                if N("ENTITY::IS_ENTITY_DEAD", "h->b", van) == true then
                    text_me("The Moocher is wrecked. This rental is over.")
                    finish("wrecked")
                else
                    r.at = place_of(van)
                    store()
                end
            else
                -- After a load or a restart: take the one that stands there, or put it back.
                van = nil
                local far = apart(me, r.at)
                if far < SEEN_FROM then
                    local there = moochers(r.at, 6)[1]
                    if there ~= nil then
                        van = there
                        log("found the rented RV where it stood")
                    elseif far > CLEAR_OF then
                        order(r.at, 0)
                        log("putting the rented RV back")
                    end
                end
            end
        end
        keep_blip()
    end

    -- Drawing on the phone, in its pixels (690 x 1206, y down) --------------------------------------------------------
    local W, H = 690, 1206
    local WARM = 3 -- frames drawn before it goes on the phone; an empty one shows the lock screen
    type Colour = { number }
    local pics: { [string]: { key: string, hash: number } } = {}
    local loaded = false
    local target, target_was, linked, drawn = -1, -1, false, 0
    local phone: string? = nil

    local FACES: { [string]: { px: number, ascent: number, glyphs: { [number]: { number } } } } = {
        regular = { px = 40, ascent = 39, glyphs = {
        [32] = {0, 0, 0, 0, 0, 0, 11.0},
        [33] = {353, 745, 16, 33, -2, 8, 12.0},
        [34] = {369, 745, 23, 33, -2, 8, 19.0},
        [35] = {392, 745, 29, 33, -2, 8, 25.0},
        [36] = {356, 552, 30, 42, -2, 3, 26.0},
        [37] = {421, 745, 43, 33, -2, 8, 39.0},
        [38] = {464, 745, 30, 33, -2, 8, 26.0},
        [39] = {494, 745, 16, 33, -2, 8, 12.0},
        [40] = {774, 597, 19, 40, -2, 6, 15.0},
        [41] = {793, 597, 19, 40, -2, 6, 15.0},
        [42] = {510, 745, 24, 33, -2, 8, 20.0},
        [43] = {1297, 878, 30, 25, -2, 16, 26.0},
        [44] = {0, 904, 16, 15, -2, 33, 12.0},
        [45] = {1841, 878, 22, 19, -2, 22, 18.0},
        [46] = {360, 904, 16, 9, -2, 32, 12.0},
        [47] = {1109, 597, 18, 39, -2, 6, 14.0},
        [48] = {534, 745, 29, 33, -2, 8, 25.0},
        [49] = {563, 745, 20, 33, -2, 8, 16.0},
        [50] = {583, 745, 28, 33, -2, 8, 24.0},
        [51] = {611, 745, 29, 33, -2, 8, 25.0},
        [52] = {640, 745, 30, 33, -2, 8, 26.0},
        [53] = {670, 745, 28, 33, -2, 8, 24.0},
        [54] = {698, 745, 29, 33, -2, 8, 25.0},
        [55] = {727, 745, 27, 33, -2, 8, 23.0},
        [56] = {754, 745, 29, 33, -2, 8, 25.0},
        [57] = {783, 745, 29, 33, -2, 8, 25.0},
        [58] = {1327, 878, 16, 25, -2, 16, 12.0},
        [59] = {72, 845, 16, 32, -2, 16, 12.0},
        [60] = {798, 845, 30, 26, -2, 15, 26.0},
        [61] = {1594, 878, 30, 22, -2, 19, 26.0},
        [62] = {828, 845, 30, 26, -2, 15, 26.0},
        [63] = {812, 745, 24, 33, -2, 8, 20.0},
        [64] = {812, 597, 43, 40, -2, 9, 39.0},
        [65] = {836, 745, 32, 33, -2, 8, 28.0},
        [66] = {868, 745, 30, 33, -2, 8, 26.0},
        [67] = {898, 745, 33, 33, -2, 8, 29.0},
        [68] = {931, 745, 33, 33, -2, 8, 29.0},
        [69] = {964, 745, 28, 33, -2, 8, 24.0},
        [70] = {992, 745, 28, 33, -2, 8, 24.0},
        [71] = {1020, 745, 34, 33, -2, 8, 30.0},
        [72] = {1054, 745, 34, 33, -2, 8, 30.0},
        [73] = {1088, 745, 15, 33, -2, 8, 11.0},
        [74] = {1103, 745, 27, 33, -2, 8, 23.0},
        [75] = {1130, 745, 31, 33, -2, 8, 27.0},
        [76] = {1161, 745, 27, 33, -2, 8, 23.0},
        [77] = {1188, 745, 40, 33, -2, 8, 36.0},
        [78] = {1228, 745, 34, 33, -2, 8, 30.0},
        [79] = {1262, 745, 35, 33, -2, 8, 31.0},
        [80] = {1297, 745, 30, 33, -2, 8, 26.0},
        [81] = {1243, 638, 35, 36, -2, 8, 31.0},
        [82] = {1327, 745, 30, 33, -2, 8, 26.0},
        [83] = {1357, 745, 30, 33, -2, 8, 26.0},
        [84] = {1387, 745, 30, 33, -2, 8, 26.0},
        [85] = {1417, 745, 34, 33, -2, 8, 30.0},
        [86] = {1451, 745, 32, 33, -2, 8, 28.0},
        [87] = {1483, 745, 43, 33, -2, 8, 39.0},
        [88] = {1526, 745, 31, 33, -2, 8, 27.0},
        [89] = {1557, 745, 31, 33, -2, 8, 27.0},
        [90] = {1588, 745, 29, 33, -2, 8, 25.0},
        [91] = {1761, 552, 19, 41, -2, 5, 15.0},
        [92] = {1127, 597, 18, 39, -2, 6, 14.0},
        [93] = {1780, 552, 19, 41, -2, 5, 15.0},
        [94] = {88, 845, 23, 32, -2, 9, 19.0},
        [95] = {415, 904, 23, 8, -2, 36, 18.0},
        [96] = {1760, 638, 17, 35, -2, 6, 13.0},
        [97] = {858, 845, 26, 26, -2, 15, 22.0},
        [98] = {1617, 745, 29, 33, -2, 8, 25.0},
        [99] = {884, 845, 27, 26, -2, 15, 23.0},
        [100] = {1646, 745, 29, 33, -2, 8, 25.0},
        [101] = {911, 845, 27, 26, -2, 15, 23.0},
        [102] = {1777, 638, 19, 35, -2, 6, 15.0},
        [103] = {658, 710, 29, 34, -2, 15, 25.0},
        [104] = {1675, 745, 28, 33, -2, 8, 24.0},
        [105] = {687, 710, 14, 34, -2, 7, 10.0},
        [106] = {386, 552, 15, 42, -3, 7, 10.0},
        [107] = {1703, 745, 26, 33, -2, 8, 22.0},
        [108] = {1729, 745, 14, 33, -2, 8, 10.0},
        [109] = {938, 845, 39, 26, -2, 15, 35.0},
        [110] = {977, 845, 28, 26, -2, 15, 24.0},
        [111] = {1005, 845, 28, 26, -2, 15, 24.0},
        [112] = {701, 710, 29, 34, -2, 15, 25.0},
        [113] = {730, 710, 29, 34, -2, 15, 25.0},
        [114] = {1033, 845, 19, 26, -2, 15, 15.0},
        [115] = {1052, 845, 25, 26, -2, 15, 21.0},
        [116] = {289, 845, 17, 31, -2, 10, 13.0},
        [117] = {1077, 845, 28, 26, -2, 15, 24.0},
        [118] = {1105, 845, 26, 26, -2, 15, 22.0},
        [119] = {1131, 845, 37, 26, -2, 15, 33.0},
        [120] = {1168, 845, 26, 26, -2, 15, 22.0},
        [121] = {759, 710, 26, 34, -2, 15, 22.0},
        [122] = {1194, 845, 26, 26, -2, 15, 22.0},
        [123] = {1799, 552, 21, 41, -2, 5, 17.0},
        [124] = {1934, 198, 17, 52, -2, -2, 13.0},
        [125] = {1820, 552, 21, 41, -2, 5, 17.0},
        [126] = {1671, 878, 30, 20, -2, 21, 26.0},
        [183] = {1701, 878, 16, 20, -2, 21, 12.0},
        } },
        medium = { px = 40, ascent = 39, glyphs = {
        [32] = {0, 0, 0, 0, 0, 0, 11.0},
        [33] = {1165, 779, 16, 33, -2, 8, 12.0},
        [34] = {1181, 779, 24, 33, -2, 8, 20.0},
        [35] = {1205, 779, 30, 33, -2, 8, 26.0},
        [36] = {281, 597, 30, 41, -2, 4, 26.0},
        [37] = {1235, 779, 44, 33, -2, 8, 40.0},
        [38] = {1279, 779, 30, 33, -2, 8, 26.0},
        [39] = {1309, 779, 17, 33, -2, 8, 13.0},
        [40] = {882, 597, 19, 40, -2, 6, 15.0},
        [41] = {901, 597, 19, 40, -2, 6, 15.0},
        [42] = {1326, 779, 25, 33, -2, 8, 21.0},
        [43] = {1427, 878, 31, 25, -2, 16, 27.0},
        [44] = {37, 904, 16, 15, -2, 33, 12.0},
        [45] = {1948, 878, 23, 18, -2, 23, 19.0},
        [46] = {304, 904, 16, 10, -2, 31, 12.0},
        [47] = {1280, 597, 19, 39, -2, 6, 15.0},
        [48] = {1351, 779, 30, 33, -2, 8, 26.0},
        [49] = {1381, 779, 21, 33, -2, 8, 17.0},
        [50] = {1402, 779, 29, 33, -2, 8, 25.0},
        [51] = {1431, 779, 29, 33, -2, 8, 25.0},
        [52] = {1460, 779, 30, 33, -2, 8, 26.0},
        [53] = {1490, 779, 28, 33, -2, 8, 24.0},
        [54] = {1518, 779, 29, 33, -2, 8, 25.0},
        [55] = {1547, 779, 27, 33, -2, 8, 23.0},
        [56] = {1574, 779, 29, 33, -2, 8, 25.0},
        [57] = {1603, 779, 29, 33, -2, 8, 25.0},
        [58] = {1458, 878, 16, 25, -2, 16, 12.0},
        [59] = {205, 845, 17, 32, -2, 16, 13.0},
        [60] = {698, 845, 31, 27, -2, 14, 27.0},
        [61] = {1624, 878, 31, 22, -2, 19, 27.0},
        [62] = {729, 845, 31, 27, -2, 14, 27.0},
        [63] = {1632, 779, 25, 33, -2, 8, 21.0},
        [64] = {920, 597, 43, 40, -2, 9, 39.0},
        [65] = {1657, 779, 32, 33, -2, 8, 28.0},
        [66] = {1689, 779, 30, 33, -2, 8, 26.0},
        [67] = {1719, 779, 33, 33, -2, 8, 29.0},
        [68] = {1752, 779, 33, 33, -2, 8, 29.0},
        [69] = {1785, 779, 28, 33, -2, 8, 24.0},
        [70] = {1813, 779, 28, 33, -2, 8, 24.0},
        [71] = {1841, 779, 34, 33, -2, 8, 30.0},
        [72] = {1875, 779, 34, 33, -2, 8, 30.0},
        [73] = {1909, 779, 15, 33, -2, 8, 11.0},
        [74] = {1924, 779, 27, 33, -2, 8, 23.0},
        [75] = {1951, 779, 32, 33, -2, 8, 28.0},
        [76] = {1983, 779, 27, 33, -2, 8, 23.0},
        [77] = {0, 812, 41, 33, -2, 8, 37.0},
        [78] = {41, 812, 34, 33, -2, 8, 30.0},
        [79] = {75, 812, 35, 33, -2, 8, 31.0},
        [80] = {110, 812, 30, 33, -2, 8, 26.0},
        [81] = {320, 675, 35, 35, -2, 8, 31.0},
        [82] = {140, 812, 30, 33, -2, 8, 26.0},
        [83] = {170, 812, 30, 33, -2, 8, 26.0},
        [84] = {200, 812, 30, 33, -2, 8, 26.0},
        [85] = {230, 812, 34, 33, -2, 8, 30.0},
        [86] = {264, 812, 32, 33, -2, 8, 28.0},
        [87] = {296, 812, 44, 33, -2, 8, 40.0},
        [88] = {340, 812, 32, 33, -2, 8, 28.0},
        [89] = {372, 812, 32, 33, -2, 8, 28.0},
        [90] = {404, 812, 30, 33, -2, 8, 26.0},
        [91] = {963, 597, 19, 40, -2, 6, 15.0},
        [92] = {1299, 597, 19, 39, -2, 6, 15.0},
        [93] = {982, 597, 19, 40, -2, 6, 15.0},
        [94] = {434, 812, 23, 33, -2, 8, 19.0},
        [95] = {438, 904, 23, 8, -2, 37, 19.0},
        [96] = {355, 675, 17, 35, -2, 6, 13.0},
        [97] = {0, 878, 27, 26, -2, 15, 23.0},
        [98] = {457, 812, 29, 33, -2, 8, 25.0},
        [99] = {27, 878, 27, 26, -2, 15, 23.0},
        [100] = {486, 812, 29, 33, -2, 8, 25.0},
        [101] = {54, 878, 28, 26, -2, 15, 24.0},
        [102] = {1424, 710, 19, 34, -2, 7, 15.0},
        [103] = {1443, 710, 29, 34, -2, 15, 25.0},
        [104] = {515, 812, 28, 33, -2, 8, 24.0},
        [105] = {1472, 710, 14, 34, -2, 7, 10.0},
        [106] = {1052, 552, 15, 42, -3, 7, 10.0},
        [107] = {543, 812, 26, 33, -2, 8, 22.0},
        [108] = {569, 812, 14, 33, -2, 8, 10.0},
        [109] = {82, 878, 40, 26, -2, 15, 36.0},
        [110] = {122, 878, 28, 26, -2, 15, 24.0},
        [111] = {150, 878, 28, 26, -2, 15, 24.0},
        [112] = {1486, 710, 29, 34, -2, 15, 25.0},
        [113] = {1515, 710, 29, 34, -2, 15, 25.0},
        [114] = {178, 878, 19, 26, -2, 15, 15.0},
        [115] = {197, 878, 26, 26, -2, 15, 22.0},
        [116] = {306, 845, 18, 31, -2, 10, 14.0},
        [117] = {223, 878, 28, 26, -2, 15, 24.0},
        [118] = {251, 878, 27, 26, -2, 15, 23.0},
        [119] = {278, 878, 37, 26, -2, 15, 33.0},
        [120] = {315, 878, 26, 26, -2, 15, 22.0},
        [121] = {1544, 710, 27, 34, -2, 15, 23.0},
        [122] = {341, 878, 26, 26, -2, 15, 22.0},
        [123] = {1001, 597, 22, 40, -2, 6, 18.0},
        [124] = {1951, 198, 18, 52, -2, -2, 14.0},
        [125] = {1023, 597, 22, 40, -2, 6, 18.0},
        [126] = {1717, 878, 31, 20, -2, 21, 27.0},
        [183] = {1655, 878, 16, 21, -2, 20, 12.0},
        } },
        semibold = { px = 60, ascent = 59, glyphs = {
        [32] = {0, 0, 0, 0, 0, 0, 14.0},
        [33] = {30, 310, 18, 49, -2, 13, 14.0},
        [34] = {461, 359, 31, 48, -2, 13, 27.0},
        [35] = {492, 359, 41, 48, -2, 13, 37.0},
        [36] = {471, 136, 42, 61, -2, 7, 38.0},
        [37] = {403, 258, 58, 50, -2, 12, 54.0},
        [38] = {48, 310, 43, 49, -2, 13, 38.0},
        [39] = {533, 359, 20, 48, -2, 13, 16.0},
        [40] = {856, 198, 23, 59, -2, 11, 19.0},
        [41] = {879, 198, 23, 59, -2, 11, 19.0},
        [42] = {553, 359, 35, 48, -2, 13, 31.0},
        [43] = {1407, 638, 43, 36, -2, 25, 39.0},
        [44] = {1748, 878, 18, 20, -2, 50, 14.0},
        [45] = {1530, 878, 30, 25, -2, 36, 26.0},
        [46] = {142, 904, 18, 14, -2, 48, 14.0},
        [47] = {1297, 198, 25, 57, -2, 11, 21.0},
        [48] = {461, 258, 42, 50, -2, 12, 38.0},
        [49] = {588, 359, 27, 48, -2, 13, 23.0},
        [50] = {91, 310, 39, 49, -2, 12, 35.0},
        [51] = {503, 258, 41, 50, -2, 12, 37.0},
        [52] = {615, 359, 43, 48, -2, 13, 39.0},
        [53] = {130, 310, 40, 49, -2, 13, 36.0},
        [54] = {544, 258, 40, 50, -2, 12, 36.0},
        [55] = {658, 359, 36, 48, -2, 13, 32.0},
        [56] = {584, 258, 40, 50, -2, 12, 36.0},
        [57] = {624, 258, 40, 50, -2, 12, 36.0},
        [58] = {905, 675, 18, 35, -2, 27, 14.0},
        [59] = {224, 552, 18, 43, -2, 27, 14.0},
        [60] = {1730, 597, 43, 38, -2, 23, 39.0},
        [61] = {324, 845, 43, 31, -2, 30, 39.0},
        [62] = {1773, 597, 43, 38, -2, 23, 39.0},
        [63] = {170, 310, 37, 49, -2, 13, 33.0},
        [64] = {0, 198, 64, 60, -2, 13, 60.0},
        [65] = {694, 359, 46, 48, -2, 13, 42.0},
        [66] = {740, 359, 43, 48, -2, 13, 39.0},
        [67] = {664, 258, 47, 50, -2, 12, 43.0},
        [68] = {783, 359, 46, 48, -2, 13, 42.0},
        [69] = {829, 359, 40, 48, -2, 13, 36.0},
        [70] = {869, 359, 38, 48, -2, 13, 34.0},
        [71] = {711, 258, 48, 50, -2, 12, 44.0},
        [72] = {907, 359, 47, 48, -2, 13, 43.0},
        [73] = {954, 359, 19, 48, -2, 13, 15.0},
        [74] = {207, 310, 37, 49, -2, 13, 33.0},
        [75] = {973, 359, 44, 48, -2, 13, 40.0},
        [76] = {1017, 359, 37, 48, -2, 13, 33.0},
        [77] = {1054, 359, 57, 48, -2, 13, 53.0},
        [78] = {1111, 359, 47, 48, -2, 13, 43.0},
        [79] = {759, 258, 49, 50, -2, 12, 45.0},
        [80] = {1158, 359, 42, 48, -2, 13, 38.0},
        [81] = {1648, 198, 49, 53, -2, 12, 45.0},
        [82] = {1200, 359, 43, 48, -2, 13, 39.0},
        [83] = {808, 258, 42, 50, -2, 12, 38.0},
        [84] = {1243, 359, 42, 48, -2, 13, 38.0},
        [85] = {244, 310, 46, 49, -2, 13, 42.0},
        [86] = {1285, 359, 45, 48, -2, 13, 41.0},
        [87] = {1330, 359, 63, 48, -2, 13, 59.0},
        [88] = {1393, 359, 45, 48, -2, 13, 41.0},
        [89] = {1438, 359, 45, 48, -2, 13, 40.0},
        [90] = {1483, 359, 42, 48, -2, 13, 38.0},
        [91] = {64, 198, 23, 60, -2, 10, 19.0},
        [92] = {1322, 198, 25, 57, -2, 11, 21.0},
        [93] = {87, 198, 23, 60, -2, 10, 19.0},
        [94] = {1467, 504, 31, 47, -2, 14, 27.0},
        [95] = {271, 904, 33, 11, -2, 56, 28.0},
        [96] = {1525, 359, 21, 48, -2, 13, 17.0},
        [97] = {1990, 597, 36, 37, -2, 25, 32.0},
        [98] = {290, 310, 39, 49, -2, 13, 35.0},
        [99] = {0, 638, 37, 37, -2, 25, 33.0},
        [100] = {329, 310, 39, 49, -2, 13, 35.0},
        [101] = {37, 638, 37, 37, -2, 25, 33.0},
        [102] = {1546, 359, 25, 48, -2, 13, 21.0},
        [103] = {1571, 359, 39, 48, -2, 25, 35.0},
        [104] = {1610, 359, 38, 48, -2, 13, 34.0},
        [105] = {368, 310, 18, 49, -2, 12, 14.0},
        [106] = {513, 136, 20, 61, -4, 12, 14.0},
        [107] = {1648, 359, 37, 48, -2, 13, 32.0},
        [108] = {1685, 359, 18, 48, -2, 13, 14.0},
        [109] = {1450, 638, 56, 36, -2, 25, 52.0},
        [110] = {1506, 638, 38, 36, -2, 25, 34.0},
        [111] = {74, 638, 38, 37, -2, 25, 34.0},
        [112] = {1703, 359, 39, 48, -2, 25, 35.0},
        [113] = {1742, 359, 39, 48, -2, 25, 35.0},
        [114] = {923, 675, 25, 35, -2, 26, 21.0},
        [115] = {112, 638, 34, 37, -2, 25, 30.0},
        [116] = {120, 552, 25, 44, -2, 17, 21.0},
        [117] = {1544, 638, 38, 36, -2, 26, 34.0},
        [118] = {948, 675, 36, 35, -2, 26, 32.0},
        [119] = {984, 675, 52, 35, -2, 26, 48.0},
        [120] = {1036, 675, 36, 35, -2, 26, 32.0},
        [121] = {1498, 504, 36, 47, -2, 26, 32.0},
        [122] = {1072, 675, 34, 35, -2, 26, 30.0},
        [123] = {110, 198, 29, 60, -2, 10, 25.0},
        [124] = {999, 0, 24, 77, -2, -2, 20.0},
        [125] = {139, 198, 29, 60, -2, 10, 25.0},
        [126] = {569, 845, 43, 28, -2, 33, 39.0},
        [183] = {400, 845, 18, 30, -2, 31, 14.0},
        } },
        bold = { px = 60, ascent = 59, glyphs = {
        [32] = {0, 0, 0, 0, 0, 0, 13.0},
        [33] = {1194, 310, 19, 49, -2, 13, 15.0},
        [34] = {1890, 408, 32, 48, -2, 13, 28.0},
        [35] = {1922, 408, 43, 48, -3, 13, 38.0},
        [36] = {1128, 136, 43, 61, -2, 6, 39.0},
        [37] = {1416, 258, 60, 50, -2, 12, 56.0},
        [38] = {1213, 310, 44, 49, -2, 13, 39.0},
        [39] = {1965, 408, 20, 48, -2, 13, 16.0},
        [40] = {902, 198, 24, 59, -2, 11, 20.0},
        [41] = {926, 198, 24, 59, -2, 11, 20.0},
        [42] = {1985, 408, 36, 48, -2, 13, 32.0},
        [43] = {1582, 638, 43, 36, -2, 25, 39.0},
        [44] = {1793, 878, 19, 20, -2, 50, 15.0},
        [45] = {1232, 878, 31, 26, -2, 35, 27.0},
        [46] = {75, 904, 19, 15, -2, 47, 15.0},
        [47] = {1347, 198, 26, 57, -2, 11, 22.0},
        [48] = {1476, 258, 43, 50, -2, 12, 39.0},
        [49] = {2021, 408, 27, 48, -2, 13, 23.0},
        [50] = {1257, 310, 40, 49, -2, 12, 36.0},
        [51] = {182, 258, 41, 51, -2, 11, 37.0},
        [52] = {0, 456, 43, 48, -2, 13, 39.0},
        [53] = {1297, 310, 40, 49, -2, 13, 36.0},
        [54] = {223, 258, 41, 51, -2, 11, 37.0},
        [55] = {43, 456, 37, 48, -2, 13, 33.0},
        [56] = {264, 258, 41, 51, -2, 11, 37.0},
        [57] = {1519, 258, 41, 50, -2, 12, 37.0},
        [58] = {1790, 675, 19, 35, -2, 27, 15.0},
        [59] = {289, 552, 19, 43, -2, 27, 15.0},
        [60] = {1432, 597, 43, 39, -2, 22, 39.0},
        [61] = {29, 845, 43, 33, -2, 28, 39.0},
        [62] = {1475, 597, 43, 39, -2, 22, 39.0},
        [63] = {1337, 310, 38, 49, -2, 13, 34.0},
        [64] = {412, 198, 64, 60, -2, 13, 60.0},
        [65] = {80, 456, 47, 48, -2, 13, 43.0},
        [66] = {127, 456, 43, 48, -2, 13, 39.0},
        [67] = {1560, 258, 48, 50, -2, 12, 44.0},
        [68] = {170, 456, 46, 48, -2, 13, 42.0},
        [69] = {216, 456, 40, 48, -2, 13, 36.0},
        [70] = {256, 456, 39, 48, -2, 13, 35.0},
        [71] = {1608, 258, 48, 50, -2, 12, 44.0},
        [72] = {295, 456, 47, 48, -2, 13, 43.0},
        [73] = {342, 456, 20, 48, -2, 13, 16.0},
        [74] = {1375, 310, 38, 49, -2, 13, 34.0},
        [75] = {362, 456, 45, 48, -2, 13, 41.0},
        [76] = {407, 456, 37, 48, -2, 13, 33.0},
        [77] = {444, 456, 58, 48, -2, 13, 54.0},
        [78] = {502, 456, 48, 48, -2, 13, 44.0},
        [79] = {1656, 258, 49, 50, -2, 12, 45.0},
        [80] = {550, 456, 42, 48, -2, 13, 38.0},
        [81] = {1733, 198, 49, 53, -2, 12, 45.0},
        [82] = {592, 456, 43, 48, -2, 13, 39.0},
        [83] = {1705, 258, 43, 50, -2, 12, 39.0},
        [84] = {635, 456, 42, 48, -2, 13, 38.0},
        [85] = {1413, 310, 46, 49, -2, 13, 42.0},
        [86] = {677, 456, 47, 48, -2, 13, 42.0},
        [87] = {724, 456, 64, 48, -2, 13, 60.0},
        [88] = {788, 456, 46, 48, -2, 13, 42.0},
        [89] = {834, 456, 46, 48, -2, 13, 41.0},
        [90] = {880, 456, 42, 48, -2, 13, 38.0},
        [91] = {476, 198, 24, 60, -2, 10, 20.0},
        [92] = {1373, 198, 26, 57, -2, 11, 22.0},
        [93] = {500, 198, 24, 60, -2, 10, 20.0},
        [94] = {1609, 504, 32, 47, -2, 14, 28.0},
        [95] = {238, 904, 33, 12, -2, 56, 29.0},
        [96] = {922, 456, 22, 48, -2, 13, 18.0},
        [97] = {620, 638, 37, 37, -2, 25, 33.0},
        [98] = {1459, 310, 40, 49, -2, 13, 36.0},
        [99] = {657, 638, 37, 37, -2, 25, 33.0},
        [100] = {1499, 310, 40, 49, -2, 13, 36.0},
        [101] = {694, 638, 38, 37, -2, 25, 34.0},
        [102] = {944, 456, 26, 48, -2, 13, 22.0},
        [103] = {970, 456, 40, 48, -2, 25, 36.0},
        [104] = {1010, 456, 39, 48, -2, 13, 35.0},
        [105] = {1049, 456, 19, 48, -2, 13, 15.0},
        [106] = {524, 198, 22, 60, -5, 13, 15.0},
        [107] = {1068, 456, 38, 48, -2, 13, 33.0},
        [108] = {1106, 456, 19, 48, -2, 13, 15.0},
        [109] = {1625, 638, 57, 36, -2, 25, 53.0},
        [110] = {1682, 638, 39, 36, -2, 25, 35.0},
        [111] = {732, 638, 39, 37, -2, 25, 35.0},
        [112] = {1125, 456, 40, 48, -2, 25, 36.0},
        [113] = {1165, 456, 40, 48, -2, 25, 36.0},
        [114] = {1809, 675, 26, 35, -2, 26, 22.0},
        [115] = {771, 638, 35, 37, -2, 25, 31.0},
        [116] = {145, 552, 26, 44, -2, 17, 22.0},
        [117] = {1721, 638, 39, 36, -2, 26, 35.0},
        [118] = {1835, 675, 37, 35, -2, 26, 33.0},
        [119] = {1872, 675, 53, 35, -2, 26, 49.0},
        [120] = {1925, 675, 36, 35, -2, 26, 32.0},
        [121] = {1641, 504, 37, 47, -2, 26, 33.0},
        [122] = {1961, 675, 35, 35, -2, 26, 31.0},
        [123] = {546, 198, 30, 60, -2, 10, 26.0},
        [124] = {1023, 0, 25, 77, -2, -2, 21.0},
        [125] = {576, 198, 30, 60, -2, 10, 26.0},
        [126] = {470, 845, 43, 29, -2, 32, 39.0},
        [183] = {418, 845, 19, 30, -2, 31, 15.0},
        } },
        huge = { px = 140, ascent = 136, glyphs = {
        [48] = {456, 0, 95, 109, -2, 30, 91.0},
        [49] = {727, 0, 59, 106, -2, 32, 55.0},
        [50] = {551, 0, 88, 108, -2, 30, 84.0},
        [51] = {95, 0, 91, 110, -2, 29, 87.0},
        [52] = {786, 0, 96, 106, -2, 32, 92.0},
        [53] = {639, 0, 88, 107, -2, 32, 84.0},
        [54] = {186, 0, 90, 110, -2, 29, 86.0},
        [55] = {882, 0, 81, 106, -2, 32, 77.0},
        [56] = {276, 0, 90, 110, -2, 29, 86.0},
        [57] = {366, 0, 90, 110, -2, 29, 86.0},
        [36] = {0, 0, 95, 136, -2, 17, 91.0},
        [46] = {760, 845, 38, 27, -2, 112, 34.0},
        [44] = {1723, 552, 38, 42, -2, 117, 34.0},
        [45] = {1868, 198, 66, 53, -2, 85, 62.0},
        [32] = {0, 0, 0, 0, 0, 0, 30.0},
        } },
    }

    local function load_pictures()
        if loaded or vise.gameui.picture_load == nil then
            return
        end
        loaded = true
        for _, name in { "px", "round", "glyphs", "photo", "icon" } do
            local id = "paradise_rv_" .. name
            local ok, key, why = pcall(vise.gameui.picture_load, "private_domicile/" .. id .. ".png", id)
            if ok and key then
                pics[name] = { key = tostring(key), hash = vise.joaat(id) }
                if name == "icon" then
                    icon_key = tostring(key)
                end
            else
                log("picture " .. id .. " not loaded: " .. tostring(if ok then why else key))
            end
        end
    end

    local function phone_in_hand(ped: string): string?
        local ok, model = try("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", ped)
        if ok then
            for _, hand in { "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" } do
                local there, e = try(hand, "h->h", ped)
                if there and e ~= nil and vise.native.handle_valid(e) then
                    local fine, m = try("ENTITY::GET_ENTITY_MODEL", "h->u32", e)
                    if fine and m == model then
                        return e
                    end
                end
            end
        end
        return nil
    end

    local function detach()
        if target >= 0 then
            if linked and phone ~= nil and target_was >= 0 and exists(phone) then
                try("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", phone, 0, target_was)
            end
            try("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", target)
        end
        target, target_was, phone, linked, drawn = -1, -1, nil, false, 0
    end

    local function frame(paint: () -> ())
        local p = if pics.px ~= nil and pics.glyphs ~= nil then phone_in_hand(player()) else nil
        if p == nil or (phone ~= nil and p ~= phone) then
            detach()
        end
        if p == nil then
            return
        end
        if target < 0 then
            local ok, id = try("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", W, H, 28, false)
            if not ok or type(id) ~= "number" or id < 0 then
                return
            end
            target, phone = id, p
            local fine, was = try("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", p, 0)
            target_was = if fine and type(was) == "number" then was else -1
        end
        try("HUD::SET_TEXT_RENDER_ID", "i32->", target)
        local ok, why = pcall(paint)
        try("HUD::SET_TEXT_RENDER_ID", "i32->", 0)
        if not ok then
            log("phone screen: " .. tostring(why))
            detach()
            return
        end
        drawn += 1
        if not linked and drawn >= WARM then
            try("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", phone, 0, target)
            linked = true
        end
    end

    local function sprite(name: string, x: number, y: number, w: number, h: number, c: Colour, a: number, u1: number, v1: number,
        u2: number, v2: number)
        local p = pics[name]
        if p ~= nil then
            N("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV", "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->", p.key, p.hash,
                (x + w / 2) / W, (y + h / 2) / H, w / W, h / H, 0, c[1], c[2], c[3], math.floor(a * 255 + 0.5), u1, v1, u2, v2)
        end
    end
    local function rect(x: number, y: number, w: number, h: number, c: Colour)
        sprite("px", x, y, w, h, c, 1, 0.25, 0.25, 0.75, 0.75)
    end
    local function box(x: number, y: number, w: number, h: number, r: number, c: Colour)
        rect(x + r, y, w - 2 * r, h, c)
        rect(x, y + r, r, h - 2 * r, c)
        rect(x + w - r, y + r, r, h - 2 * r, c)
        sprite("round", x, y, r, r, c, 1, 0, 0, 0.5, 0.5)
        sprite("round", x + w - r, y, r, r, c, 1, 0.5, 0, 1, 0.5)
        sprite("round", x, y + h - r, r, r, c, 1, 0, 0.5, 0.5, 1)
        sprite("round", x + w - r, y + h - r, r, r, c, 1, 0.5, 0.5, 1, 1)
    end
    local function width(s: string, face: string, size: number): number
        local f, w = FACES[face], 0
        for i = 1, #s do
            local g = f.glyphs[string.byte(s, i)]
            w += if g ~= nil then g[7] else 0
        end
        return w * size / f.px
    end
    -- One line of text around the height `cy`; shrinks to fit `room`.
    local function words(x: number, cy: number, s: string, face: string, size: number, c: Colour, align: string?, room: number?)
        local f = FACES[face]
        local w = width(s, face, size)
        if room ~= nil and w > room then
            size *= room / w
            w = room
        end
        local k = size / f.px
        local pen = if align == "right" then x - w elseif align == "center" then x - w / 2 else x
        local top = cy + size * 0.727 / 2 - f.ascent * k
        for i = 1, #s do
            local g = f.glyphs[string.byte(s, i)]
            if g ~= nil then
                if g[3] > 0 then
                    sprite("glyphs", pen + g[5] * k, top + g[6] * k, g[3] * k, g[4] * k, c, 1, g[1] / 2048, g[2] / 920,
                        (g[1] + g[3]) / 2048, (g[2] + g[4]) / 920)
                end
                pen += g[7] * k
            end
        end
    end

    -- The app's screen. The phone shows colours far brighter than they are written here.
    local BG, CARD, WHITE, GREY = { 1, 2, 2 }, { 3, 6, 6 }, { 225, 225, 225 }, { 110, 118, 118 }
    local ORANGE, OFF, OFF_INK, PHOTO = { 235, 62, 18 }, { 8, 10, 10 }, { 60, 64, 64 }, { 90, 90, 90 }
    local LEFT, RIGHT = 40, 650
    local held_now = -1

    local function card(x: number, y: number, w: number, caption: string, value: string)
        box(x, y, w, 146, 28, CARD)
        words(x + 26, y + 46, caption, "regular", 26, GREY)
        words(x + 26, y + 98, value, "bold", 46, WHITE, nil, w - 52)
    end
    local function button(y: number, text: string, on: boolean, chosen: boolean)
        box(LEFT, y, RIGHT - LEFT, 104, 52, if on and chosen then ORANGE else OFF)
        words(W / 2, y + 52, text, "bold", 42, if on then WHITE else OFF_INK, "center", 540)
    end
    local function status_line(y: number)
        if note_left > 0 then
            words(W / 2, y, note, "medium", 28, ORANGE, "center", RIGHT - LEFT)
        end
    end
    local function away(at: Place): string
        if van ~= nil and exists(van) and inside(player(), van) then
            return "You're in it"
        end
        local m = apart(place_of(player()), at)
        return if m >= 1000 then string.format("%.1f km away", m / 1000) else string.format("%d m away", math.floor(m / 5 + 0.5) * 5)
    end

    local RENTED, FREE = { "bring", "return", "view" }, { "view", "rent" }
    local function rows(): { string }
        local rented = rental ~= nil
        if rented ~= rows_rented then
            rows_rented, armed = rented, false
            row = if rented then 1 else 2
        end
        return if rented then RENTED else FREE
    end
    local function line(y: number, text: string, value: string?, chosen: boolean)
        box(LEFT, y, RIGHT - LEFT, 84, 26, if chosen then ORANGE else CARD)
        words(LEFT + 30, y + 42, text, "semibold", 34, WHITE)
        if value ~= nil then
            words(RIGHT - 30, y + 42, value, "semibold", 34, if chosen then WHITE else GREY, "right")
        end
    end
    local function view_line(y: number, chosen: boolean)
        line(y, "View inside", if Settings.first then "First person" else "Third person", chosen)
    end
    local function paint()
        rect(0, 0, W, H, BG)
        sprite("photo", 0, 0, 690, 410, PHOTO, 1, 0, 0, 1, 1)
        sprite("icon", LEFT, 34, 60, 60, WHITE, 1, 0, 0, 1, 1)
        words(LEFT + 78, 64, NAME, "semibold", 42, WHITE)
        words(LEFT, 420, "'83 Willard Moocher", "semibold", 46, WHITE, nil, RIGHT - LEFT)
        local held = if held_now >= 0 then money(held_now) else "-"
        local r = rental
        local chosen = rows()[row]
        if r == nil then
            words(LEFT, 472, "Queen bed, sink, coffee and apples!", "regular", 28, GREY)
            box(LEFT, 516, RIGHT - LEFT, 190, 28, CARD)
            words(LEFT + 26, 562, "One price", "regular", 26, GREY)
            words(LEFT + 23, 634, money(PRICE), "bold", 72, WHITE)
            card(LEFT, 726, 295, "Yours until", "You leave it")
            card(LEFT + 315, 726, 295, "BuckMe", held)
            view_line(890, chosen == "view")
            if note_left > 0 and note == RETURNED then
                words(LEFT, 996, note, "semibold", 26, ORANGE, nil, RIGHT - LEFT)
                words(LEFT, 1027, "Warning: the vehicle is now locked.", "regular", 24, WHITE, nil, RIGHT - LEFT)
                words(LEFT, 1056, "Break in and we call the police.", "regular", 24, WHITE, nil, RIGHT - LEFT)
            elseif note_left > 0 then
                status_line(1022)
            else
                words(LEFT, 1004, "Dropped off on the nearest road. We pick it up if you", "regular", 26, GREY, nil, RIGHT - LEFT)
                words(LEFT, 1040, "leave it for 12 h, go 2 km away or wreck it.", "regular", 26, GREY, nil, RIGHT - LEFT)
            end
            if job ~= nil then
                button(1076, "On its way...", false, false)
            else
                button(1076, "Rent for " .. money(PRICE), held_now >= PRICE, chosen == "rent")
            end
            return
        end
        local alone = r.alone > 0
        words(LEFT, 472, if alone then "Not using it? We pick it up in" else "Yours until you leave it", "regular", 28, GREY)
        words(LEFT - 3, 552, if alone then time_words(ALONE - r.alone) else "On the road", "bold", 96, WHITE, nil, RIGHT - LEFT)
        card(LEFT, 626, 295, "Parked", away(r.at))
        card(LEFT + 315, 626, 295, "BuckMe", held)
        line(792, if job ~= nil then "On its way..." else "Bring it here", money(MOVE_FEE), chosen == "bring")
        line(886, if armed then "Press again to return it" else "Return it", nil, chosen == "return")
        view_line(980, chosen == "view")
        if note_left > 0 then
            status_line(1118)
        else
            words(LEFT, 1100, "We pick it up if you leave it for 12 h,", "regular", 26, GREY)
            words(LEFT, 1136, "go 2 km away or wreck it.", "regular", 26, GREY)
        end
    end

    -- The phone: a tile that opens a borrowed Settings screen, with ours over it ---------------------------------------
    local CHANNEL = 0xC44A10D7
    local FOCUS, ACTION, OPENED, CLOSED, BACK = 0x984750E7, 0xB841988C, 0xE15DE0A1, 0xDE4D21CB, 0x728E4B44
    local SELECT = 0xE4985CC2
    local SETTINGS = 0xA4FEB6F7
    local tile: number? = nil
    local tile_asked = false
    local open = false
    local ours_at = -1.0

    -- Off while the app is open: the Settings rows underneath click as the focus moves.
    local NAV: { number } = {}
    for _, name in { "INPUT_FRONTEND_NAV_UP", "INPUT_FRONTEND_NAV_DOWN", "INPUT_FRONTEND_NAV_LEFT", "INPUT_FRONTEND_NAV_RIGHT",
        "INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN", "INPUT_FRONTEND_LEFT", "INPUT_FRONTEND_RIGHT", "INPUT_GAME_MENU_UP",
        "INPUT_GAME_MENU_DOWN", "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT", "INPUT_CELLPHONE_UP", "INPUT_CELLPHONE_DOWN",
        "INPUT_CELLPHONE_LEFT", "INPUT_CELLPHONE_RIGHT", "INPUT_CELLPHONE_SCROLL_FORWARD", "INPUT_CELLPHONE_SCROLL_BACKWARD" } do
        table.insert(NAV, vise.joaat(name) :: number)
    end

    local function pressed(way: string): boolean
        -- Read from the pad and the keyboard themselves: the game's own controls are off here.
        return G.arrow(way)
    end

    local function accept()
        local r = rental
        local again = armed
        local chosen = rows()[row]
        armed = false
        if chosen == "view" then
            Settings.first = not Settings.first
            vise.storage.set("view_inside", if Settings.first then "first" else "third")
            if view_now ~= nil then -- at once, for someone inside
                view_now, view_time = Settings.first, 0.0
            end
        elseif r == nil then
            send_for(PRICE)
        elseif van ~= nil and exists(van) and inside(player(), van) then
            tell(if chosen == "bring" then "You're already in it." else "Step outside first.")
        elseif chosen == "bring" and van ~= nil and exists(van) and apart(place_of(player()), r.at) < NEAR then
            tell("It's already parked close by.")
        elseif chosen == "bring" then
            send_for(MOVE_FEE)
        elseif not again then
            armed = true
        elseif job == nil then
            finish("returned")
            tell(RETURNED)
            note_left = 12.0 -- three lines to read
        end
        held_now = bank(0)
    end

    local function navigate()
        for _, control in NAV do
            try("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, true)
        end
        local all = rows()
        if pressed("UP") then
            row, armed = math.max(row - 1, 1), false
        elseif pressed("DOWN") then
            row, armed = math.min(row + 1, #all), false
        end
    end

    local function launches(): number
        local n = 0
        while tile ~= nil and n < 8 do
            local ok, got = pcall(vise.gameui.phone.app_poll, tile)
            if not ok or got ~= tile then
                break
            end
            n += 1
        end
        return n
    end

    local function phone_messages()
        local ok, waiting = try("UIEVENTS::EVENTS_UI_IS_PENDING", "u32->b", CHANNEL)
        if not ok or not waiting then
            return
        end
        launches() -- older ones do not count
        local msg = buffer.create(128)
        local fine, got = try("UIEVENTS::EVENTS_UI_PEEK_MESSAGE", "u32,buf->b", CHANNEL, msg)
        if not fine or not got then
            return
        end
        local kind, arg = buffer.readu32(msg, 0), buffer.readu32(msg, 8)
        if kind == FOCUS then
            if arg ~= 0 then
                open = false -- back on the home screen
            end
        elseif kind ~= ACTION then
            return
        elseif arg == OPENED then
            if not open and (launches() > 0 or clock - ours_at < 0.5) then
                open, rows_rented = true, nil
                held_now = bank(0)
                log("app opened")
            end
        elseif arg == CLOSED or arg == BACK then
            open = false
        elseif open then
            -- Taken out of the queue, so the Settings screen underneath does not act on it.
            try("UIEVENTS::EVENTS_UI_POP_MESSAGE", "u32->", CHANNEL)
            if arg == SELECT then
                accept()
            end
        end
    end

    local function phone_tick(dt: number)
        local g = vise.gameui
        if g == nil or g.phone == nil or g.phone.app_add == nil then
            return
        end
        load_pictures()
        if not tile_asked then
            tile_asked = true
            local ok, id, why = pcall(g.phone.app_add, NAME, NAME, if pics.icon ~= nil then pics.icon.key else 0, SETTINGS)
            tile = if ok and type(id) == "number" and id ~= 0 then id else nil
            log("app tile: " .. tostring(id) .. " " .. tostring(why))
        end
        local ok, s = pcall(g.phone.screen_state)
        if ok and type(s) == "table" and s.focused_app_kind == "vise_app" and s.focused_app_id == tile then
            ours_at = clock
        end
        phone_messages()
        note_left -= dt
        if open and g.phone.is_open() == false then
            open = false
        end
        if open then
            navigate()
            frame(paint)
        else
            detach()
        end
    end

    -- For the main script ---------------------------------------------------------------------------------------------
    local look_in = 0.0
    function M.tick(dt: number, speak: (string, string) -> ())
        say = speak
        clock += dt
        look_in -= dt
        if look_in <= 0 then
            look_in = 0.5
            look_after()
            if open then
                held_now = bank(0)
            end
        end
        work(dt)
        phone_tick(dt)
        send_texts(dt)
    end

    function M.unload()
        pcall(detach)
        pcall(function()
            if leaving ~= nil and exists(leaving) and not inside(player(), leaving) then
                put_away(leaving)
            end
        end)
        if blip ~= nil then
            pcall(GameUI.remove_blip, blip)
        end
        if tile ~= nil then
            pcall(vise.gameui.phone.app_remove, tile)
        end
    end

    return M
end)()
-- <<< rental

local function lights(dt: number)
    local vehicle = rv
    if not frozen or vehicle == nil then
        lit_at, night_in = nil, 0.0
        return
    end
    night_in -= dt
    if night_in <= 0 then
        night_in = 1.0
        is_night = G.exists(vehicle) and G.night()
    end
    if not is_night then
        return
    end
    local at = lit_at
    if at == nil then
        at = {}
        for _, light in LIGHTS do
            local x, y, z = G.world(vehicle, light.at)
            table.insert(at, { x, y, z })
        end
        lit_at = at
    end
    for i, p in at do
        G.light(p[1], p[2], p[3], LIGHTS[i])
    end
end

vise.on_tick(function(dt: number)
    frame_dt = dt
    pcall(lights, dt)
    if job == nil then
        local ok, why = pcall(idle, dt)
        if not ok then
            fail("idle: " .. tostring(why))
        end
        return
    end
    local alive, calm = pcall(function()
        return G.exists(rv) and G.calm(G.player())
    end)
    if not alive or not calm then
        fail("interrupted")
    end
end)

vise.on_tick(function(_dt: number)
    local sequence = job
    if sequence == nil then
        return
    end
    local mine = run_number
    local ok, why = pcall(sequence)
    if run_number ~= mine then
        return -- already reset
    elseif ok then
        job = nil
    else
        fail("sequence: " .. tostring(why))
    end
end)

vise.on_tick(function(dt: number)
    pcall(Energy.tick, dt)
end)

local rental_said: string? = nil
vise.on_tick(function(dt: number)
    local ok, why = pcall(Rental.tick, dt, function(title: string, body: string)
        pcall(GameUI.notice, "tip", title, body, { seconds = 7 }) -- the game's left notice: rental news matters
    end)
    if not ok and tostring(why) ~= rental_said then
        rental_said = tostring(why)
        log("rental: " .. tostring(why))
    end
end)

vise.on_unload(function(reason: string)
    if reason ~= "shutdown" then
        fail("unload")
        pcall(unfit)
        pcall(outside_view)
        pcall(Rental.unload)
    end
end)

log("ready")
