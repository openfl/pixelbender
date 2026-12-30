import haxe.io.Bytes;
import pixelbender.GLSLSource;
import pixelbender.Program;
import sys.io.File;

/**
	Prints the GLSL of a program. Usage: Show <file.pbj or hex digits>
**/
class Show
{
	public static function main():Void
	{
		var from = Sys.args()[0];
		var bytes = sys.FileSystem.exists(from) ? File.getBytes(from) : Bytes.ofHex(from);
		Sys.println(new GLSLSource(Program.read(bytes)).fragment);
	}
}
