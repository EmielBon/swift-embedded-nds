//---------------------------------------------------------------------------------
//
//  Swift port of the BlocksDS graphics_3d/point_light example.
//  Original C by Antonio Niño Díaz, 2024 (CC0-1.0).
//
//  This example shows how to fake point lights using the hardware directional
//  lights of the GPU. For each object and each light, we calculate the direction
//  from the light to the object and the distance to it, and use the distance to
//  calculate the intensity of the light. The direction of the hardware light is
//  that direction turned into a unit vector.
//
//  All positions are f32 (20.12 fixed point).
//
//---------------------------------------------------------------------------------

import NDS

/// A 3D vector of f32 (20.12 fixed point) components.
struct Vec3 {
	var x: Int32
	var y: Int32
	var z: Int32

	init(_ x: Int32, _ y: Int32, _ z: Int32) {
		self.x = x
		self.y = y
		self.z = z
	}

	init(_ x: Float, _ y: Float, _ z: Float) {
		self.init(floattof32(x), floattof32(y), floattof32(z))
	}

	static func - (a: Vec3, b: Vec3) -> Vec3 {
		Vec3(a.x - b.x, a.y - b.y, a.z - b.z)
	}

	/// Divide each component by an f32 constant.
	static func / (a: Vec3, b: Int32) -> Vec3 {
		Vec3(Math.divf32(a.x, b), Math.divf32(a.y, b), Math.divf32(a.z, b))
	}

	var length: Int32 {
		Math.sqrtf32(Math.mulf32(x, x) + Math.mulf32(y, y) + Math.mulf32(z, z))
	}
}

struct Light {
	var position: Vec3
	// 5-bit color components (0...31)
	var r: Int32
	var g: Int32
	var b: Int32
	var attenuation: Int32

	var color: Color { Color(r: UInt8(r), g: UInt8(g), b: UInt8(b)) }
}

func drawBox(center: Vec3, size: Vec3, color: Color) {

	// Begin and end coordinates. The wrapping operators match the C original,
	// where a coordinate outside the v16 range (+/-8.0) wraps and doesn't trap.
	let bx = f32tov16(center.x) &- (f32tov16(size.x) / 2)
	let ex = f32tov16(center.x) &+ (f32tov16(size.x) / 2)
	let by = f32tov16(center.y) &- (f32tov16(size.y) / 2)
	let ey = f32tov16(center.y) &+ (f32tov16(size.y) / 2)
	let bz = f32tov16(center.z) &- (f32tov16(size.z) / 2)
	let ez = f32tov16(center.z) &+ (f32tov16(size.z) / 2)

	let bla = floattov16(1.0)

	GL.color(color)

	GL.begin(.quads)

	GL.vertex16(bx, by, bz)
	GL.vertex16(bx, ey, bz)
	GL.vertex16(ex, ey, bz)
	GL.vertex16(ex, by, bz)

	GL.vertex16(bx, by, ez)
	GL.vertex16(ex, by, ez)
	GL.vertex16(ex, ey, ez)
	GL.vertex16(bx, ey, ez)

	GL.vertex16(bx, by, bz)
	GL.vertex16(ex, by, bz)
	GL.vertex16(ex, by, ez)
	GL.vertex16(bx, by, ez)

	GL.vertex16(bx, ey, bz)
	GL.vertex16(bx, ey, ez)
	GL.vertex16(ex, ey, ez)
	GL.vertex16(ex, ey, bz)

	GL.vertex16(bx, by, bz)
	GL.vertex16(bx, by, ez)
	GL.vertex16(bx, ey, ez)
	GL.vertex16(bx, ey, bz)

	GL.vertex16(ex, by, bz)
	GL.vertex16(ex, ey, bz)
	GL.vertex16(ex, ey, ez)
	GL.vertex16(ex, by, ez)

	GL.end()
}

/// Draw three lines from the origin to `position`: along X, then Z, then Y.
func draw3Axis(to position: Vec3, color: Color) {
	let one = inttov16(1)

	GL.color(color)

	GL.pushMatrix()

	// This will let us go over the limit of +/-8.0 of v16
	GL.scalef32(position.x, position.y, position.z)

	// Each line is a triangle with two equal vertices
	GL.begin(.triangles)

	GL.vertex16(0, 0, 0)
	GL.vertex16(one, 0, 0)
	GL.vertex16(one, 0, 0)

	GL.vertex16(one, 0, 0)
	GL.vertex16(one, 0, one)
	GL.vertex16(one, 0, one)

	GL.vertex16(one, 0, one)
	GL.vertex16(one, one, one)
	GL.vertex16(one, one, one)

	GL.end()

	GL.popMatrix(1)
}

/// Set up hardware light `id` to point from `light` to `object`, with the
/// intensity reduced by the distance. This needs to be called for every light
/// for every object.
func setupPointLight(_ id: Int32, _ light: Light, object: Vec3) {
	let lightToObject = object - light.position
	let distance = lightToObject.length
	let direction = lightToObject / distance

	let falloff = Math.mulf32(light.attenuation, Math.mulf32(distance, distance))

	let r = min(Math.divf32(inttof32(light.r), falloff), light.r)
	let g = min(Math.divf32(inttof32(light.g), falloff), light.g)
	let b = min(Math.divf32(inttof32(light.b), falloff), light.b)

	GL.light(id, color: Color(r: UInt8(r), g: UInt8(g), b: UInt8(b)),
	         x: floattov10(f32tofloat(direction.x)),
	         y: floattov10(f32tofloat(direction.y)),
	         z: floattov10(f32tofloat(direction.z)))
}

/// Move `position` with the D-pad (X/Y axes) and the X/B buttons (Z axis).
func move(_ position: inout Vec3, keys: Key) {
	let step: Int32 = 3 << 5

	if keys.contains(.up)    { position.y += step }
	if keys.contains(.down)  { position.y -= step }
	if keys.contains(.left)  { position.x -= step }
	if keys.contains(.right) { position.x += step }
	if keys.contains(.x)     { position.z -= step }
	if keys.contains(.b)     { position.z += step }
}

GL.initialize()
Console.demoInit()

Video.setMode(.mode0_3D)

// Setup the rear plane
GL.clearColor(r: 0, g: 0, b: 0, a: 0) // Set BG to black
// The BG and polygons will have the same ID unless a polygon is highlighted
GL.clearPolyID(0)
GL.clearDepth(0x7FFF)

// Setup the camera
GL.lookAt(eye: (0.0, 2.0, 6.0), center: (0.0, 1.0, 0.0), up: (0.0, 1.0, 0.0))

// Set the viewport to fullscreen
GL.viewport(0, 0, 255, 191)

// Setup the projection matrix for regular drawing
GL.matrixMode(.projection)
GL.loadIdentity()
GL.perspective(fovy: 60, aspect: 256.0 / 192.0, near: 0.1, far: 20)

// Use the modelview matrix while drawing
GL.matrixMode(.modelview)

// Setup some material properties
GL.material(GL_AMBIENT, .black)
GL.material(GL_DIFFUSE, .white)
GL.material(GL_SPECULAR, .black)
GL.material(GL_EMISSION, .black)

var teapot0 = Vec3(1.9, 1.5, 0.0)
var teapot1 = Vec3(-1.6, 1.7, 1.5)

var light0 = Light(position: Vec3(2.9, 1.4, 1.1),
                   r: 31, g: 15, b: 0, attenuation: floattof32(1000.0))
var light1 = Light(position: Vec3(-0.4, 1.4, 2.0),
                   r: 10, g: 0, b: 31, attenuation: floattof32(100.0))

// Stable pointer to the linked display-list blob
let teapotModel = nds_asset_teapot_bin()!.assumingMemoryBound(to: UInt32.self)

let litPolygons = POLY_ALPHA(31) | UInt32(POLY_CULL_BACK.rawValue)
                | UInt32(POLY_FORMAT_LIGHT0.rawValue) | UInt32(POLY_FORMAT_LIGHT1.rawValue)
let debugPolygons = POLY_ALPHA(31) | UInt32(POLY_CULL_NONE.rawValue)

let gray = Color(r: 20, g: 20, b: 20)
let boxSize = Vec3(0.1, 0.1, 0.1)

Console.print("PAD/X/B: Move object\n")
Console.print("\n")
Console.print("PAD/X/B:          Light 1\n")
Console.print("PAD/X/B + SELECT: Light 0\n")
Console.print("PAD/X/B + L:      Teapot 0\n")
Console.print("PAD/X/B + R:      Teapot 1\n")
Console.print("\n")
Console.print("START: Exit to loader\n")

while true {
	// Handle key input
	Keys.scan()
	let keys = Keys.held

	if keys.contains(.l) {
		move(&teapot0, keys: keys)
	} else if keys.contains(.r) {
		move(&teapot1, keys: keys)
	} else if keys.contains(.select) {
		move(&light0.position, keys: keys)
	} else {
		move(&light1.position, keys: keys)
	}

	GL.polyFmt(litPolygons)

	GL.pushMatrix()
	setupPointLight(0, light0, object: teapot0)
	setupPointLight(1, light1, object: teapot0)
	GL.translatef32(teapot0.x, teapot0.y, teapot0.z)
	GL.callList(teapotModel)
	GL.popMatrix(1)

	GL.pushMatrix()
	setupPointLight(0, light0, object: teapot1)
	setupPointLight(1, light1, object: teapot1)
	GL.translatef32(teapot1.x, teapot1.y, teapot1.z)
	GL.callList(teapotModel)
	GL.popMatrix(1)

	// Debug information on the 3D screen
	// ----------------------------------

	// This draws some polygons so that it's easier to identify the position
	// of each object and light on the screen.

	GL.polyFmt(debugPolygons)

	// Draw directions to each teapot
	draw3Axis(to: teapot0, color: gray)
	draw3Axis(to: teapot1, color: gray)

	// Draw directions to each light, and the light boxes
	draw3Axis(to: light0.position, color: light0.color)
	drawBox(center: light0.position, size: boxSize, color: light0.color)

	draw3Axis(to: light1.position, color: light1.color)
	drawBox(center: light1.position, size: boxSize, color: light1.color)

	// Draw box at origin of coordinates
	drawBox(center: Vec3(Int32(0), 0, 0), size: boxSize, color: gray)

	GL.flush(0)

	System.waitForVBlank()

	if keys.contains(.start) { break }
}
