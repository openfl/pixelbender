import haxe.Json;
import openfl.Lib;
import openfl.Vector;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.Shader;
import openfl.display.ShaderInput;
import openfl.display.ShaderJob;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.display.ShaderPrecision;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display._internal.Context3DShaderRunner;
import openfl.errors.Error;
import openfl.filters.ShaderFilter;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;
import openfl.utils.Endian;

/**
	Runs the cases that AIR was asked in OpenFL with the library, and writes what comes out in the way that
	tools/air/Ask.as does.
**/
@:access(openfl.display.ShaderInput)
@:access(openfl.display.ShaderParameter)
@:access(openfl.display3D.Context3D)
class Player extends Sprite
{
	public function new()
	{
		super();

		#if js
		var cases:Array<Dynamic> = untyped window.CASES;
		#else
		var cases:Array<Dynamic> = Json.parse(sys.io.File.getContent(Sys.getEnv("CASES")));
		var file = sys.io.File.write(Sys.getEnv("ANSWERS"));
		#end
		var lines = [];

		for (item in cases)
		{
			if (item.sweep != null || Reflect.hasField(item, "damaged")) continue;
			#if sys
			file.writeString(Json.stringify({id: item.id, says: answer(item)}) + "\n");
			file.flush();
			#else
			lines.push(Json.stringify({id: item.id, says: answer(item)}));
			#end
		}

		#if js
		var element = js.Browser.document.createElement("pre");
		element.id = "answers";
		element.textContent = "ANSWERS\n" + lines.join("\n") + "\nEND";
		js.Browser.document.body.appendChild(element);
		#else
		file.close();
		Sys.exit(0);
		#end
	}

	private function answer(item:Dynamic):Dynamic
	{
		if (item.set != null) return setting(item.set);
		var said:Dynamic = {};
		var where = "load";

		try
		{
			var shader = new Shader();
			var code = bytes(item.code);
			code.position = item.position == null ? 0 : item.position;
			shader.byteCode = code;
			where = "precision";
			if (item.precision != null) shader.precisionHint = item.precision == "fast" ? ShaderPrecision.FAST : ShaderPrecision.FULL;
			if (item.data != null) said.data = describe(shader.data);
			if (item.compile == true) said.compiles = compile(shader, item.broken);
			if (item.width == null) return said;
			where = "set";

			for (name in Reflect.fields(item.inputs))
			{
				setInput(Reflect.field(shader.data, name), Reflect.field(item.inputs, name));
			}

			for (name in Reflect.fields(item.params))
			{
				setParameter(Reflect.field(shader.data, name), Reflect.field(item.params, name));
			}

			where = "start";

			if (item.way != null)
			{
				said.out = drawn(shader, item);
				return said;
			}

			var target:Dynamic = item.target == "vector" ? new Vector<Float>() : item.target == "bitmap" ? new BitmapData(item.width, item.height, true,
				0) : new ByteArray();
			if (item.target != "vector" && item.target != "bitmap") (target : ByteArray).endian = Endian.LITTLE_ENDIAN;
			new ShaderJob(shader, target, item.width, item.height).start(true);
			said.out = result(target, item.target);
		}
		catch (e:Error)
		{
			said.error = {where: where, type: Type.getClassName(Type.getClass(e)), id: e.errorID, message: e.message};
		}
		catch (e:Dynamic)
		{
			said.error = {where: where, type: "?", id: -1, message: Std.string(e)};
		}

		return said;
	}

	// What the graphics driver says of the GLSL of a program that is not run: null when it takes it
	// `broken` is something wrong to add, to see that this notices it
	private function compile(shader:Shader, broken:String):String
	{
		var gl = Lib.current.stage.context3D.gl;
		var program = gl.createProgram();

		for (part in [{type: gl.VERTEX_SHADER, source: shader.glVertexSource}, {type: gl.FRAGMENT_SHADER, source: shader.glFragmentSource + (broken == null ? "" : broken)}])
		{
			var one = gl.createShader(part.type);
			gl.shaderSource(one, part.source);
			gl.compileShader(one);
			if (gl.getShaderParameter(one, gl.COMPILE_STATUS) == 0) return "" + gl.getShaderInfoLog(one);
			gl.attachShader(program, one);
			gl.deleteShader(one);
		}

		gl.linkProgram(program);
		var log = gl.getProgramParameter(program, gl.LINK_STATUS) == 0 ? "" + gl.getProgramInfoLog(program) : null;
		gl.deleteProgram(program);
		return log;
	}

	// A bitmap that is a texture, as only OpenGL runs shaders
	private function draw(sources:Array<DisplayObject>, width:Int, height:Int):BitmapData
	{
		var context = Lib.current.stage.context3D;
		var texture = context.createRectangleTexture(width, height, BGRA, true);
		context.setRenderToTexture(texture);
		context.clear(0, 0, 0, 0);
		context.setRenderToBackBuffer();
		var bitmapData = BitmapData.fromTexture(texture);
		for (source in sources) bitmapData.draw(source);
		var result = BitmapData.fromImage(Context3DShaderRunner.readImage(context, texture, width, height, true));
		texture.dispose();
		return result;
	}

	private function drawn(shader:Shader, item:Dynamic):String
	{
		var target:BitmapData = null;
		var parent = new Sprite();

		if (item.way == "filter")
		{
			target = new BitmapData(item.width, item.height, true, 0);
			var from = picture(item.picture);
			if (item.behind != null) target = picture(item.behind);
			if (item.self) target = from;
			var r:Array<Float> = item.rect;
			var p:Array<Float> = item.point;
			target.applyFilter(from, r != null ? new Rectangle(r[0], r[1], r[2], r[3]) : from.rect, p != null ? new Point(p[0], p[1]) : new Point(2, 2),
				filter(shader, item));
			return result(target, "bitmap");
		}
		else if (item.way == "shown")
		{
			var shown = new Bitmap(picture(item.picture));
			shown.x = shown.y = item.at != null ? item.at : 2;
			shown.scaleX = shown.scaleY = item.scale != null ? item.scale : 1;
			if (item.alpha != null) shown.alpha = item.alpha;
			shown.filters = item.twice ? [filter(shader, item), filter(shader, item)] : [filter(shader, item)];
			parent.addChild(shown);
		}
		else if (item.way == "fill")
		{
			var m:Array<Float> = item.matrix;
			var matrix = m != null ? new Matrix(m[0], m[1], m[2], m[3], m[4], m[5]) : null;
			var shape = new Shape();
			shape.graphics.beginShaderFill(shader, matrix);
			shape.graphics.drawRect(0, 0, 5, 5);
			shape.x = shape.y = 1;
			if (item.alpha != null) shape.alpha = item.alpha;
			parent.addChild(shape);
		}
		else
		{
			var behind = new BitmapData(item.width, item.height, true, 0);
			behind.fillRect(new Rectangle(0, 0, 3, 5), 0xff204060);
			behind.fillRect(new Rectangle(3, 0, 1, 5), 0x80ff8040);
			var bitmap = new Bitmap(picture(item.picture));
			bitmap.x = bitmap.y = 1;
			bitmap.blendShader = shader;
			parent.addChild(new Bitmap(behind));
			parent.addChild(bitmap);
		}

		return result(draw([parent], item.width, item.height), "bitmap");
	}

	private function filter(shader:Shader, item:Dynamic):ShaderFilter
	{
		var filter = new ShaderFilter(shader);
		if (item.extension != null) filter.leftExtension = filter.rightExtension = filter.topExtension = filter.bottomExtension = item.extension;
		return filter;
	}

	private function picture(from:Dynamic):BitmapData
	{
		var bitmap = new BitmapData(from.width, from.height, from.transparent != false, 0);
		bitmap.setPixels(new Rectangle(0, 0, from.width, from.height), bytes(from.data));
		return bitmap;
	}

	private function setting(list:Array<String>):Dynamic
	{
		var shader = new Shader();
		var said:Array<Dynamic> = [];
		var before = shader.data;

		for (code in list)
		{
			var one:Dynamic = {};

			try
			{
				shader.byteCode = code == null ? null : bytes(code);
			}
			catch (e:Error)
			{
				one.error = {type: Type.getClassName(Type.getClass(e)), id: e.errorID, message: e.message};
			}

			one.data = describe(shader.data);
			one.same = shader.data == before;
			before = shader.data;
			said.push(one);
		}

		return {"set": said};
	}

	private function setInput(input:ShaderInput<Dynamic>, from:Dynamic):Void
	{
		if (from.kind == "bitmap")
		{
			input.input = picture(from);
			return;
		}

		input.width = from.width;
		input.height = from.height;

		if (from.kind == "vector")
		{
			var vector = new Vector<Float>();
			var list:Array<Dynamic> = numbers(from.data);
			for (number in list) vector.push(number);
			input.input = vector;
		}
		else
		{
			var values = new ByteArray();
			values.endian = Endian.LITTLE_ENDIAN;
			var big = bytes(from.data);
			for (i in 0...Std.int(big.length / 4))
			{
				var place = i * 4;
				values.writeByte(big[place + 3]);
				values.writeByte(big[place + 2]);
				values.writeByte(big[place + 1]);
				values.writeByte(big[place]);
			}
			values.position = 0;
			input.input = values;
		}
	}

	private function setParameter(parameter:Dynamic, from:Dynamic):Void
	{
		var list = numbers(from);
		var kind:ShaderParameterType = parameter.type;

		if (kind == BOOL || kind == BOOL2 || kind == BOOL3 || kind == BOOL4)
		{
			// As a project does it, which knows no type here
			parameter.value = list.copy();
		}
		else if (kind == INT || kind == INT2 || kind == INT3 || kind == INT4)
		{
			(parameter : ShaderParameter<Int>).value = [for (value in list) Std.int(value)];
		}
		else
		{
			(parameter : ShaderParameter<Float>).value = [for (value in list) (value : Float)];
		}
	}

	private function numbers(from:Dynamic):Array<Dynamic>
	{
		if ((from is Array)) return from;
		var big = bytes(from);
		big.endian = Endian.BIG_ENDIAN;
		return [for (i in 0...Std.int(big.length / 4)) big.readFloat()];
	}

	private function result(target:Dynamic, kind:String):String
	{
		if (kind == "bitmap")
		{
			var bitmap:BitmapData = target;
			return hex(bitmap.getPixels(bitmap.rect), 1);
		}

		if (kind == "vector")
		{
			var big = new ByteArray();
			big.endian = Endian.BIG_ENDIAN;
			for (number in (target : Vector<Float>)) big.writeDouble(number);
			return hex(big, 1);
		}

		return hex(target, 4);
	}

	private function describe(value:Dynamic):Dynamic
	{
		if (value == null) return {type: "null", value: "null"};
		if ((value is Array)) return {type: "Array", value: [for (part in (value : Array<Dynamic>)) describe(part)]};
		if ((value is String)) return {type: "String", value: value};
		if ((value is Int)) return {type: "int", value: Std.string(value)};
		if ((value is Float)) return {type: "Number", value: Std.string(value)};
		if ((value is Bool)) return {type: "Boolean", value: Std.string(value)};

		var fields:Dynamic = {};
		var order:Array<String> = [];
		var type = Type.getClass(value);
		var known = type == null ? [] : Type.getInstanceFields(type);

		for (name in Reflect.fields(value))
		{
			if (known.indexOf(name) != -1 && name != "name") continue;
			order.push(name);
			Reflect.setField(fields, name, describe(Reflect.field(value, name)));
		}

		var said:Dynamic = {type: type == null ? "ShaderData" : Type.getClassName(type), order: order, fields: fields};
		if ((value is ShaderInput)) said.own = {channels: value.channels, width: value.width, height: value.height};
		else if (type != null) said.own = {type: Std.string(value.type), value: describe(value.value)};
		return said;
	}

	private static function bytes(from:String):ByteArray
	{
		var list = new ByteArray();
		list.endian = Endian.BIG_ENDIAN;
		for (i in 0...from.length >> 1) list.writeByte(Std.parseInt("0x" + from.substr(i * 2, 2)));
		list.position = 0;
		return list;
	}

	private static function hex(from:ByteArray, group:Int):String
	{
		var parts = new StringBuf();
		for (i in 0...from.length) parts.add(StringTools.hex(from[group == 1 ? i : i - i % 4 + 3 - i % 4], 2).toLowerCase());
		return parts.toString();
	}
}
