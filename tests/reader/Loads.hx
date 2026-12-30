import haxe.Json;
import haxe.io.Bytes;
import pixelbender.GLSLSource;
import pixelbender.Program;
import pixelbender.ProgramError;
import sys.io.File;

/**
	Reads each of the programs that AIR 32 was given and compares: whether it loads, else with which error. It writes the
	GLSL of those that load too, which has to end well for all of them.
	Usage: Loads <loading cases> <loading answers> <running cases> <running answers>
**/
class Loads
{
	public static function main():Void
	{
		var arguments = Sys.args();
		var count = 0, wrong = 0;

		for (i in 0...Std.int(arguments.length / 2))
		{
			var cases:Array<Dynamic> = Json.parse(File.getContent(arguments[i * 2]));
			var answers:Dynamic = Json.parse(File.getContent(arguments[i * 2 + 1]));

			for (item in cases)
			{
				var says:Dynamic = Reflect.field(answers, item.id).says;
				if (Reflect.hasField(item, "set")) continue;

				if (Reflect.hasField(item, "sweep"))
				{
					var expected = sweep(item, says);
					count += expected.count;
					wrong += expected.wrong;
				}
				else if (Reflect.hasField(item, "damaged"))
				{
					var expected = damage(Bytes.ofHex(item.code), item.damaged, says.loads, item.id);
					count += expected.count;
					wrong += expected.wrong;
				}
				else
				{
					var error = says.error != null && says.error.where == "load" ? says.error.id : 0;
					var ours = load(Bytes.ofHex(item.code));
					count++;
					if (error != ours)
					{
						wrong++;
						Sys.println(item.id + ": AIR " + error + ", here " + ours);
					}
				}
			}
		}

		Sys.println(count + " programs, " + wrong + " otherwise than in AIR");
		Sys.exit(wrong == 0 ? 0 : 1);
	}

	private static function load(bytes:Bytes):Int
	{
		try
		{
			new GLSLSource(Program.read(bytes));
			return 0;
		}
		catch (error:ProgramError)
		{
			return error.id;
		}
	}

	private static function sweep(item:Dynamic, says:Dynamic):{count:Int, wrong:Int}
	{
		var at:Array<{at:Int, values:Array<Int>}> = item.sweep;
		var place = [for (one in at) 0];
		var loads:String = says.loads;
		var errors:Array<String> = says.errors;
		var wrong = 0;

		for (i in 0...loads.length)
		{
			var bytes = Bytes.ofHex(item.code);
			for (j in 0...at.length)
			{
				if (at[j].at < bytes.length) bytes.set(at[j].at, at[j].values[place[j]]);
			}
			if (item.cut == true) bytes = bytes.sub(0, place[0]);

			var letter = loads.charCodeAt(i);
			var expected = letter == ".".code ? 0 : Std.parseInt(errors[letter - "a".code].split(" ")[1]);
			var ours = load(bytes);

			if (ours != expected)
			{
				if (wrong++ < 5) Sys.println(item.id + " " + [for (j in 0...at.length) StringTools.hex(at[j].values[place[j]])] + " " + place + ": AIR " + expected + ", here "
					+ ours);
			}

			var j = at.length - 1;
			while (j >= 0 && ++place[j] == at[j].values.length) place[j--] = 0;
		}

		return {count: loads.length, wrong: wrong};
	}

	private static function damage(bytes:Bytes, value:Int, loads:String, id:String):{count:Int, wrong:Int}
	{
		var expected = [], i = 0, wrong = 0;

		while (i < loads.length)
		{
			switch (loads.charAt(i))
			{
				case ".":
					expected.push(0);
				case "a":
					expected.push(2004);
				default:
					expected.push(Std.parseInt(loads.substr(i + 1, 4)));
					i += 5;
			}
			i++;
		}

		for (i in 0...bytes.length)
		{
			var kept = bytes.get(i);
			bytes.set(i, value);
			var ours = load(bytes);
			bytes.set(i, kept);

			if (ours != expected[i])
			{
				wrong++;
				Sys.println(id + " byte " + i + ": AIR " + expected[i] + ", here " + ours);
			}
		}

		return {count: bytes.length, wrong: wrong};
	}
}
