package pixelbender;

/**
	The types of parameters and metadata.
**/
#if (haxe_ver >= 4.0) enum #else @:enum #end abstract ValueType(Int) from Int to Int
{
	public var FLOAT = 0x01;
	public var FLOAT2 = 0x02;
	public var FLOAT3 = 0x03;
	public var FLOAT4 = 0x04;
	public var FLOAT2X2 = 0x05;
	public var FLOAT3X3 = 0x06;
	public var FLOAT4X4 = 0x07;
	public var INT = 0x08;
	public var INT2 = 0x09;
	public var INT3 = 0x0A;
	public var INT4 = 0x0B;
	public var STRING = 0x0C;
	public var BOOL = 0x0D;
	public var BOOL2 = 0x0E;
	public var BOOL3 = 0x0F;
	public var BOOL4 = 0x10;

	/**
		How many numbers a value of this type has, or 0 for a string and for a
		type there is no such thing as.
	**/
	public var length(get, never):Int;

	/**
		The number of rows and columns of a matrix, or 0.
	**/
	public var matrixSize(get, never):Int;

	private function get_length():Int
	{
		return switch (this)
		{
			case FLOAT, INT, BOOL: 1;
			case FLOAT2, INT2, BOOL2: 2;
			case FLOAT3, INT3, BOOL3: 3;
			case FLOAT4, INT4, BOOL4, FLOAT2X2: 4;
			case FLOAT3X3: 9;
			case FLOAT4X4: 16;
			default: 0;
		}
	}

	private function get_matrixSize():Int
	{
		return switch (this)
		{
			case FLOAT2X2: 2;
			case FLOAT3X3: 3;
			case FLOAT4X4: 4;
			default: 0;
		}
	}

	public inline function isFloat():Bool
	{
		return this >= 0x01 && this <= 0x07;
	}

	public inline function isInt():Bool
	{
		return this >= 0x08 && this <= 0x0B;
	}

	public inline function isBool():Bool
	{
		return this >= 0x0D && this <= 0x10;
	}
}
