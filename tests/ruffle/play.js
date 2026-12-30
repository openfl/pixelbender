// What a script of AS3 sees of OpenFL: its getters and setters as plain properties, and Flash's unsigned colors.
var said = [], proxies = new WeakMap(), targets = new WeakMap();
function unwrap(value) { return Array.isArray(value) && value.some(function(item) { return targets.has(Object(item)); }) ? value.map(unwrap) : bare(value); }
function bare(value) { return value !== null && typeof value == "object" && targets.has(value) ? targets.get(value) : value; }
function accessors(target) { return target.__properties__ || {}; }
function isNumbers(target) { return typeof target.get == "function" && typeof target.set == "function" || target instanceof HOST.classes.ByteArray; }
function wrap(value)
{
	if (value === null || typeof value != "object" && typeof value != "function" || targets.has(value)) return value;
	if (Array.isArray(value)) return value.some(function(item) { return item instanceof HOST.classes.ShaderFilter; }) ? value.map(wrap) : value;
	if (proxies.has(value)) return proxies.get(value);
	var proxy = new Proxy(value,
	{
		get: function(target, name)
		{
			// AS3 asks an object for its text where JavaScript asks for its value
			if (name == Symbol.toPrimitive) return function() { return proxy.toString(); };
			if (typeof name == "symbol") return target[name];
			if (name == "type" && target instanceof HOST.classes.ShaderParameter) return HOST.typeName(target.type);
			if (/^\d+$/.test(name) && isNumbers(target)) return target.get(+name);
			if (name == "toString" && !(target instanceof Error) && (!target.toString || target.toString == Object.prototype.toString || /^Shader/.test(type(target)))) return function() { return "[object " + type(target) + "]"; };
			if (name == "getStackTrace") return function() { return String(proxy); };
			var getter = accessors(target)["get_" + name];
			var found = getter ? target[getter]() : target[name];
			if (name == "data" && target instanceof HOST.classes.Shader) data.add(found);
			if (typeof found != "function") return wrap(found);
			return function()
			{
				var result = found.apply(target, Array.prototype.map.call(arguments, function(argument)
				{
					return typeof argument != "function" ? unwrap(argument) : function(event) { return argument(wrap(event)); };
				}));
				return /^getPixel/.test(name) ? result >>> 0 : wrap(result);
			};
		},
		set: function(target, name, value)
		{
			value = unwrap(value);
			if (target instanceof HOST.classes.ByteArray && /^\d+$/.test(name)) { var at = target.position; target.position = +name; target.writeByte(value); target.position = at; }
			else if (/^\d+$/.test(name) && isNumbers(target)) target.set(+name, value);
			else if (accessors(target)["set_" + name]) target[accessors(target)["set_" + name]](value);
			else target[name] = value;
			return true;
		}
	});
	proxies.set(value, proxy);
	targets.set(proxy, value);
	return proxy;
}
function constructor(type)
{
	var made = function() { return wrap(new (Function.prototype.bind.apply(type, [null].concat(Array.prototype.map.call(arguments, unwrap))))()); };
	made.type = type;
	return made;
}
function caught(error) { return wrap(error && error.unwrap ? error.unwrap() : error); }
function is(value, type) { return unwrap(value) instanceof type.type; }
function each(value) { return Array.isArray(value) ? value : Object.values(value); }
function trace() { said.push(Array.prototype.map.call(arguments, String).join(" ")); }
function int(value) { return value | 0; }
function uint(value) { return value >>> 0; }
function VectorNumber(length, fixed) { return wrap(HOST.vector(length | 0, !!fixed)); }
// A plain object of OpenFL's is a ShaderData
function type(target)
{
	for (var name in HOST.classes) if (target instanceof HOST.classes[name]) return name;
	return data.has(target) ? "ShaderData" : "Object";
}
var data = new WeakSet();
// Only the properties that are not of the class itself, and none of a string
function names(value)
{
	var target = unwrap(value), kind = target !== null && typeof target == "object" ? type(target) : "";
	if (kind == "") return [];
	if (kind == "ShaderInput" || kind == "ShaderParameter") return Object.keys(target).filter(function(name) { return !/^__|^(index|type|value|channels|filter|height|input|mipFilter|width|wrap)$/.test(name); });
	return Object.keys(target);
}
function describe(value) { return "[object " + (unwrap(value).__class__ ? unwrap(value).__class__.__name__ : "Object").split(".").pop() + "]"; }
function getQualifiedClassName(value)
{
	var target = unwrap(value);
	if (target === null) return "null";
	if (typeof target == "string") return "String";
	if (typeof target == "number") return (target | 0) === target ? "int" : "Number";
	if (typeof target == "boolean") return "Boolean";
	if (Array.isArray(target)) return "Array";
	return type(target) == "Object" ? "Object" : "flash.display::" + type(target);
}
var Endian = {LITTLE_ENDIAN: "littleEndian", BIG_ENDIAN: "bigEndian"}, URLLoaderDataFormat = {BINARY: 0};
var AS_Event = {COMPLETE: "complete"}, IOErrorEvent = {IO_ERROR: "ioError"};
function embed(data)
{
	return function()
	{
		if (images[data]) return wrap(HOST.image(images[data]));
		return wrap(HOST.bytes(Array.prototype.map.call(atob(data), function(letter) { return letter.charCodeAt(0); })));
	};
}
var images = {};
function START()
{
	for (var name in HOST.classes) window["AS_" + name] = constructor(HOST.classes[name]);
	window.AS_ShaderData = function(bytes) { var made = HOST.data(unwrap(bytes)); data.add(made); return wrap(made); };
	var root = HOST.root, shown = wrap(root), scale = NO_SCALE ? 1 : Math.min(root.stage.stageWidth / STAGE[0], root.stage.stageHeight / STAGE[1]);
	shown.scaleX = shown.scaleY = scale;
	shown.x = (root.stage.stageWidth - STAGE[0] * scale) / 2;
	shown.y = (root.stage.stageHeight - STAGE[1] * scale) / 2;
	wrap(root.stage).color = COLOR;
	try { TEST(wrap(HOST.root)); }
	catch (error) { said.push("STOPPED " + (error && error.stack || error)); }
}
function FINISH()
{
	var element = document.createElement("pre");
	element.textContent = "ANSWER\n" + JSON.stringify({said: said.join("\n"), picture: document.querySelector("canvas").toDataURL("image/png")}) + "\nEND";
	document.body.appendChild(element);
}
var getContext = HTMLCanvasElement.prototype.getContext;
HTMLCanvasElement.prototype.getContext = function(kind, options)
{
	if (kind == "webgl2" && WEBGL == 1) return null;
	return getContext.call(this, kind, Object.assign({}, options, {preserveDrawingBuffer: true}));
};
// Chrome gives no frames to a page that nobody sees
window.requestAnimationFrame = function(call) { return setTimeout(function() { call(performance.now()); }, 16); };
window.cancelAnimationFrame = clearTimeout;
