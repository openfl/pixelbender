package
{
	import flash.desktop.NativeApplication;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Shader;
	import flash.display.ShaderData;
	import flash.display.ShaderInput;
	import flash.display.ShaderJob;
	import flash.display.ShaderParameter;
	import flash.display.ShaderPrecision;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.InvokeEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.filters.ShaderFilter;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import flash.utils.Endian;
	import flash.utils.getQualifiedClassName;

	/**
		Runs the Pixel Bender programs of a file of cases in Adobe's player, and writes what it says to a file of answers.
		Numbers go in and out as the hex digits of their 32 bits, so that nothing is rounded on the way.
	**/
	public class Ask extends Sprite
	{
		private var hexes:Array = [];

		public function Ask()
		{
			for (var i:int = 0; i < 256; i++) hexes.push((i < 16 ? "0" : "") + i.toString(16));
			NativeApplication.nativeApplication.addEventListener(InvokeEvent.INVOKE, invoked);
		}

		private function invoked(event:InvokeEvent):void
		{
			var out:FileStream = new FileStream();
			try
			{
				var file:FileStream = new FileStream();
				file.open(new File(event.arguments[0]), FileMode.READ);
				var cases:Array = JSON.parse(file.readUTFBytes(file.bytesAvailable)) as Array;
				file.close();
				out.open(new File(event.arguments[1]), FileMode.WRITE);
				for each (var item:Object in cases)
				{
					// Said first, so that a program that ends the player is known by its name
					trace("CASE " + item.id);
					out.writeUTFBytes(JSON.stringify({id: item.id, says: answer(item)}) + "\n");
				}
				trace("END");
			}
			catch (e:*)
			{
				trace("FAILED " + e);
			}
			out.close();
			NativeApplication.nativeApplication.exit(0);
		}

		private function answer(item:Object):Object
		{
			if (item.sweep) return sweep(item);
			if (item.set) return setting(item.set);
			if ("damaged" in item) return damaged(bytes(item.code), item.damaged);
			var said:Object = {};
			var where:String = "load";
			try
			{
				var shader:Shader = new Shader();
				var code:ByteArray = bytes(item.code);
				if (item.endian) code.endian = item.endian;
				code.position = item.position;
				shader.byteCode = code;
				where = "precision";
				if (item.precision) shader.precisionHint = item.precision == "fast" ? ShaderPrecision.FAST : ShaderPrecision.FULL;
				if (item.data) said.data = describe(shader.data, 0);
				if (!item.width) return said;
				where = "set";
				for (var name:String in item.inputs) setInput(shader.data[name], item.inputs[name]);
				for (name in item.params) shader.data[name].value = numbers(item.params[name]);
				if (item.data) said.dataSet = describe(shader.data, 0);
				where = "start";
				if (item.way)
				{
					said.out = drawn(shader, item, said);
					return said;
				}
				var target:Object = item.target == "vector" ? new Vector.<Number>() : item.target == "bitmap" ? new BitmapData(item.width, item.height, true, 0) : new ByteArray();
				if (target is ByteArray) ByteArray(target).endian = Endian.LITTLE_ENDIAN;
				new ShaderJob(shader, target, item.width, item.height).start(true);
				said.out = result(target);
			}
			catch (e:*)
			{
				said.error = {where: where, type: getQualifiedClassName(e), id: e is Error ? (e as Error).errorID : -1, message: e is Error ? (e as Error).message : String(e)};
			}
			return said;
		}

		// The program as a filter, a fill or a blend mode, as the pixels of a bitmap
		private function drawn(shader:Shader, item:Object, said:Object):String
		{
			var target:BitmapData = new BitmapData(item.width, item.height, true, 0);
			var shape:Shape = new Shape();
			if (item.way == "filter")
			{
				var filter:ShaderFilter = new ShaderFilter(shader);
				if (item.extension) filter.leftExtension = filter.rightExtension = filter.topExtension = filter.bottomExtension = item.extension;
				var from:BitmapData = picture(item.picture);
				if ("behind" in item) target = picture(item.behind);
				if (item.self) target = from;
				var rect:Rectangle = item.rect ? new Rectangle(item.rect[0], item.rect[1], item.rect[2], item.rect[3]) : from.rect;
				if (item.rect) said.rect = target.generateFilterRect(rect, filter).toString();
				target.applyFilter(from, rect, item.point ? new Point(item.point[0], item.point[1]) : new Point(2, 2), filter);
			}
			else if (item.way == "fill")
			{
				var matrix:Matrix = item.matrix ? new Matrix(item.matrix[0], item.matrix[1], item.matrix[2], item.matrix[3], item.matrix[4], item.matrix[5]) : null;
				shape.graphics.beginShaderFill(shader, matrix);
				shape.graphics.drawRect(0, 0, 5, 5);
				shape.x = shape.y = 1;
				if ("alpha" in item) shape.alpha = item.alpha;
				var parent:Sprite = new Sprite();
				parent.addChild(shape);
				target.draw(parent);
			}
			else if (item.way == "shown")
			{
				// A picture on the display list that has the filter
				var shown:Bitmap = new Bitmap(picture(item.picture));
				shown.x = shown.y = item.at || 2;
				shown.scaleX = shown.scaleY = item.scale || 1;
				shown.alpha = "alpha" in item ? item.alpha : 1;
				filter = new ShaderFilter(shader);
				if (item.extension) filter.leftExtension = filter.rightExtension = filter.topExtension = filter.bottomExtension = item.extension;
				shown.filters = item.twice ? [filter, filter] : [filter];
				parent = new Sprite();
				parent.addChild(shown);
				target.draw(parent);
			}
			else
			{
				target.fillRect(new Rectangle(0, 0, 3, 5), 0xff204060);
				target.fillRect(new Rectangle(3, 0, 1, 5), 0x80ff8040);
				var bitmap:Bitmap = new Bitmap(picture(item.picture));
				bitmap.x = bitmap.y = 1;
				bitmap.blendShader = shader;
				parent = new Sprite();
				parent.addChild(new Bitmap(target.clone()));
				parent.addChild(bitmap);
				target.fillRect(target.rect, 0);
				target.draw(parent);
			}
			return result(target);
		}

		private function picture(from:Object):BitmapData
		{
			var bitmap:BitmapData = new BitmapData(from.width, from.height, from.transparent != false, 0);
			bitmap.setPixels(new Rectangle(0, 0, from.width, from.height), bytes(from.data));
			return bitmap;
		}

		// One program after another in one shader: the error of each, and what the data is then
		private function setting(list:Array):Object
		{
			var shader:Shader = new Shader();
			var said:Array = [];
			var before:ShaderData = shader.data;
			for each (var code:* in list)
			{
				var one:Object = {};
				try
				{
					shader.byteCode = code == null ? null : bytes(code);
				}
				catch (e:Error)
				{
					one.error = {type: getQualifiedClassName(e), id: e.errorID, message: e.message};
				}
				one.data = describe(shader.data, 0);
				one.same = shader.data === before;
				before = shader.data;
				said.push(one);
			}
			return {"set": said};
		}

		// The program with each of its bytes changed to one value in turn
		private function damaged(code:ByteArray, value:int):Object
		{
			var said:String = "";
			for (var i:int = 0; i < code.length; i++)
			{
				var kept:int = code[i];
				code[i] = value;
				code.position = 0;
				try
				{
					new Shader(code);
					said += ".";
				}
				catch (e:Error)
				{
					said += e.errorID == 2004 ? "a" : "[" + e.errorID + "]";
				}
				code[i] = kept;
			}
			return {loads: said};
		}

		// Many programs that differ in a few bytes: a letter for each, "." for one that loads, else its error's place in the list
		private function sweep(item:Object):Object
		{
			var said:String = "";
			var errors:Array = [];
			var code:ByteArray = bytes(item.code);
			var at:Array = item.sweep;
			var place:Array = [];
			for (var i:int = 0; i < at.length; i++) place.push(0);
			while (true)
			{
				var one:ByteArray = new ByteArray();
				one.writeBytes(code);
				for (i = 0; i < at.length; i++) one[at[i].at] = at[i].values[place[i]];
				if (item.cut) one.length = place[0];
				one.position = 0;
				try
				{
					new Shader(one);
					said += ".";
				}
				catch (e:Error)
				{
					var name:String = getQualifiedClassName(e) + " " + e.errorID;
					if (errors.indexOf(name) == -1) errors.push(name);
					said += "abcdefgh".charAt(errors.indexOf(name));
				}
				i = at.length - 1;
				while (i >= 0 && ++place[i] == at[i].values.length) place[i--] = 0;
				if (i < 0) break;
			}
			return {loads: said, errors: errors};
		}

		private function setInput(input:ShaderInput, from:Object):void
		{
			if (from.kind == "bitmap")
			{
				input.input = picture(from);
				return;
			}
			input.width = from.width;
			input.height = from.height;
			if (from.kind == "vector") input.input = Vector.<Number>(numbers(from.data));
			else
			{
				var values:ByteArray = new ByteArray();
				values.endian = Endian.LITTLE_ENDIAN;
				var big:ByteArray = bytes(from.data);
				while (big.bytesAvailable) values.writeUnsignedInt(big.readUnsignedInt());
				values.position = 0;
				input.input = values;
			}
		}

		// Eight hex digits for each number, or an array of anything
		private function numbers(from:Object):Array
		{
			if (from is Array) return from as Array;
			var list:Array = [];
			var big:ByteArray = bytes(String(from));
			while (big.bytesAvailable) list.push(big.readFloat());
			return list;
		}

		private function result(target:Object):String
		{
			var big:ByteArray = new ByteArray();
			if (target is BitmapData) return hex(BitmapData(target).getPixels(BitmapData(target).rect));
			if (target is ByteArray)
			{
				target.position = 0;
				while (target.bytesAvailable) big.writeUnsignedInt(target.readUnsignedInt());
			}
			else for each (var value:Number in target) big.writeDouble(value);
			return hex(big);
		}

		private function describe(value:*, depth:int):Object
		{
			if (value is Array)
			{
				var list:Array = [];
				for each (var part:* in value) list.push(describe(part, depth + 1));
				return {type: "Array", value: list};
			}
			if (!(value is ShaderData) && !(value is ShaderInput) && !(value is ShaderParameter)) return {type: getQualifiedClassName(value), value: String(value)};
			var fields:Object = {};
			var order:Array = [];
			for (var name:String in value)
			{
				order.push(name);
				fields[name] = describe(value[name], depth + 1);
			}
			var said:Object = {type: getQualifiedClassName(value), order: order, fields: fields};
			if (value is ShaderInput) said.own = {channels: value.channels, width: value.width, height: value.height, index: value.index, input: String(value.input)};
			if (value is ShaderParameter) said.own = {index: value.index, type: value.type, value: describe(value.value, depth + 1), same: value.value != null && value.value === value.defaultValue};
			return said;
		}

		private function bytes(from:String):ByteArray
		{
			var list:ByteArray = new ByteArray();
			for (var i:int = 0; i < from.length; i += 2) list.writeByte(parseInt(from.substr(i, 2), 16));
			list.position = 0;
			return list;
		}

		private function hex(from:ByteArray):String
		{
			var parts:Array = [];
			for (var i:uint = 0; i < from.length; i++) parts.push(hexes[from[i]]);
			return parts.join("");
		}
	}
}
