package pixelbender;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;

/**
	Has the compiler take in what registers at OpenFL, as nothing else names it.
**/
class Include
{
	public static function run():Void
	{
		if (Context.defined("openfl") && !Context.defined("flash")) Compiler.include("pixelbender.display");
	}
}
#end
