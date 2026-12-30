import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.MovieClip;
import openfl.display.Shader;
import openfl.display.ShaderData;
import openfl.display.ShaderInput;
import openfl.display.ShaderJob;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.filters.ShaderFilter;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.net.URLLoader;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;
import openfl.Vector;

/**
	Plays a script of AS3 that ruffle.py has turned into JavaScript, with OpenFL's classes. JavaScript has AS3's rules
	for `undefined`, for arrays and for how a number is written, which Haxe has not.
**/
class Play extends Sprite
{
	private var frames:Int = 0;

	public function new()
	{
		super();

		var classes:Dynamic = {
			Bitmap: Bitmap,
			BitmapData: BitmapData,
			ByteArray: ByteArrayData,
			Matrix: Matrix,
			MovieClip: MovieClip,
			Point: Point,
			Rectangle: Rectangle,
			Shader: Shader,
			ShaderFilter: ShaderFilter,
			ShaderInput: ShaderInput,
			ShaderJob: ShaderJob,
			ShaderParameter: ShaderParameter,
			Sprite: Sprite,
			URLLoader: URLLoader,
			URLRequest: URLRequest
		};
		var window:Dynamic = js.Browser.window;
		window.HOST = {
			classes: classes,
			root: this,
			data: function(bytes:Dynamic):Dynamic return new ShaderData(bytes),
			typeName: function(type:ShaderParameterType):String return type,
			vector: function(length:Int, fixed:Bool):Dynamic return new Vector<Float>(length, fixed),
			bytes: function(values:Array<Int>):Dynamic
			{
				var bytes = new ByteArray();
				for (value in values) bytes.writeByte(value);
				bytes.position = 0;
				return bytes;
			},
			image: function(image:Dynamic):Dynamic return new Bitmap(BitmapData.fromImage(lime.graphics.Image.fromImageElement(image)))
		};

		addEventListener(Event.ENTER_FRAME, onEnterFrame);
		window.START();
	}

	private function onEnterFrame(event:Event):Void
	{
		// The picture of a frame is there with the next
		if (++frames == 12) (cast js.Browser.window : Dynamic).FINISH();
	}
}
