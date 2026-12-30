// Ruffle has this test as a movie only. This is what it does, by the names in the movie and by what it prints and shows.
package {
	public class Test extends MovieClip {
		[Embed(source = "movie:jpeg")]
		public static var PICTURE: Class;
		[Embed(source = "movie:data", mimeType="application/octet-stream")]
		public static var SHADER: Class;

		public function Test() {
			var picture: Bitmap = new PICTURE();
			var shader: Shader = new Shader(new SHADER());
			shader.data.matrixWidth.value = [4];
			shader.data.matrixHeight.value = [4];
			var lines: Array = [];
			for (var key: String in shader.data) {
				var item = shader.data[key];
				if (item is ShaderInput) lines.push("input: " + key + " Value: " + item.input);
				else if (item is ShaderParameter) lines.push("parameter: " + key + " Value: " + item.value);
				else lines.push("metadata: " + key + " Value: " + item);
			}
			lines.sort(function(a, b) { return a.split(": ")[1] < b.split(": ")[1] ? -1 : 1; });
			for each (var line in lines) trace("Shader " + line);
			// The movie draws a shape into a bitmap: the picture, larger and moved up
			var bitmap: Bitmap = new Bitmap(new BitmapData(1280, 900, true, 0xFFFFFFFF));
			bitmap.bitmapData.draw(picture.bitmapData, new Matrix(1.4222259521484375, 0, 0, 1.5, 0, -80));
			bitmap.filters = [new ShaderFilter(shader)];
			addChild(bitmap);
		}
	}
}
