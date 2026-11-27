-- vertex

#version 330 core

layout(location = 0) in vec4 pos;

out vec2 tex;

void main(void)
{
    tex         = 0.5 * ( pos.xy + vec2 ( 1.0 ) );
    gl_Position = vec4 ( pos.xy, 0.0, 1.0 );
}

-- fragment

#version 330 core

uniform float     time;

in  vec2 tex;
out vec4 color;

const float seedScale = 9999;

vec3 hash ( vec3 x )
{
	x = vec3 ( dot ( x, vec3 ( 127.1, 311.7,  74.7 ) ),
			   dot ( x, vec3 ( 269.5, 183.3, 246.1 ) ),
			   dot ( x, vec3 ( 113.5, 271.9, 124.6 ) ) );

	return fract ( sin ( x ) * 43758.5453123 );
}

uvec3 pcg3d ( in uvec3 v )
{
    v = v * 1664525u + 1013904223u;

    v.x += v.y*v.z; 
    v.y += v.z*v.x; 
    v.z += v.x*v.y;
    v   ^= v >> 16;
    v.x += v.y*v.z; 
    v.y += v.z*v.x; 
    v.z += v.x*v.y;

    return v;
}

vec3 hash_pcg3d ( in vec3 p )
{
    const float invMaxInt = 1.0 / ( 255.0 * 255.0 * 255.0 * 255.0 );	
    uvec3 v = uvec3 ( p );

    v = pcg3d ( v );
    v = pcg3d ( v );
    v = pcg3d ( v );
 
    return vec3 ( v ) * invMaxInt;
}

uint lcg_xs_24 ( inout uint state ) 
{
    uint result        = state * 747796405u + 2891336453u;
    uint hashed_result = result ^ (result >> 14);

    state = hashed_result;

    return hashed_result >> 8;
}

vec3 random ( inout uint state )
{
    const float invMaxInt = 1.0 / 16777216.0;

    uint result = lcg_xs_24 ( state );
    
    float   x = float ( result         & 0xFFu ) / float ( 0xFFu );
    float   y = float ( (result >> 8)  & 0xFFu ) / float ( 0xFFu );
    float   z = float ( (result >> 16) & 0xFFu ) / float ( 0xFFu );

    return vec3 ( x, y, z );
}

uint genSeed ( in vec3 p, in float scale )
{
    uint x    = uint ( p.x );
    uint y    = uint ( p.y + scale );
    uint z    = uint ( p.z + scale * scale);
    uint seed = lcg_xs_24 ( x ) ^ lcg_xs_24 ( y ) ^ lcg_xs_24 ( z );

        // several iterations can be run to further decorrelate threads
    for ( int i = 0; i < 3; i ++ )
    {
        seed = seed * 2654435761u + 1692572869u;
        seed = seed ^ (seed >> 18);
    }

    return seed;
}

vec3 hash2 ( in vec3 p )
{
    uint seed = genSeed ( p, seedScale );

    lcg_xs_24 ( seed );
    lcg_xs_24 ( seed );

    uint res = lcg_xs_24 ( seed );

    return random ( res );
}
	// returns closest, second closest, and cell id
vec3 voronoi ( in vec3 x )
{
    vec3  p   = floor ( x );
    vec3  f   = fract ( x );
    float id  = 0.0;
    vec2  res = vec2 ( 100.0 );
    
    for ( int k = -1; k <= 1; k++ )
      for ( int j = -1; j <= 1; j++ )
        for ( int i = -1; i <= 1; i++ )
        {
          vec3  b = vec3 ( float (i), float (j), float (k) );
          vec3  r = vec3 ( b ) - f + hash ( p + b );
          float d = dot  ( r, r );

          if ( d < res.x )
          {
	    id  = dot  ( p + b, vec3 ( 1.0,57.0,113.0 ) );
            res = vec2 ( d, res.x );			
          }
          else if ( d < res.y )
            res.y = d;
        }

    return vec3 ( sqrt ( res ), abs ( id ) );
}

vec3 smoothVoronoi ( in vec3 x, in float w )
{
    vec3  p   = floor ( x );
    vec3  f   = fract ( x );
    float id  = 0.0;
    vec2  res = vec2 ( 100.0 );
    float sum = 0.0;
    
    for ( int k = -1; k <= 1; k++ )
      for ( int j = -1; j <= 1; j++ )
        for ( int i = -1; i <= 1; i++ )
        {
          vec3  b = vec3 ( float (i), float (j), float (k) );
          vec3  r = vec3 ( b ) - f + hash ( p + b );
          float d = dot  ( r, r );

          sum += 1.0 / pow ( d, w );

          if ( d < res.x )
          {
	    id  = dot  ( p + b, vec3 ( 1.0,57.0,113.0 ) );
            res = vec2 ( d, res.x );
            			
          }
          else if ( d < res.y )
            res.y = d;
        }

//  return vec3 ( sqrt ( res ), abs ( id ) );
    sum  = pow ( 1.0 / sum, 1.0 / ( 2 * w ) );

    return vec3 ( sum );
}

vec3 hash2 ( in vec2 p )
{
	return hash2 ( vec3 ( p, 0.768687 ) );
}

float voronoise ( in vec2 x, float u, float v )
{ 
	vec2  p  = floor ( x ); 
	vec2  f  = fract ( x ); 
	float k  = 1.0 + 63.0 * pow ( 1.0 - v, 4.0 ); 
	float va = 0.0; 
	float wt = 0.0; 
	
	for ( int j = -2; j <= 2; j++ )
		for ( int i = -2; i <= 2; i++ )
		{
			vec2  g = vec2 ( float ( i ), float ( j ) );
			vec3  o = hash2 ( p + g ) * vec3 ( u, u, 1.0 );
			vec2  r = g - f + o.xy; 
			float d = dot ( r, r ); 
			float w = pow ( 1.0 - smoothstep (0.0, 1.414, sqrt(d)), k );
			
			va += w * o.z; 
			wt += w; 
		}
		
	return va / wt; 
}

float sqr ( float x )
{
    return x * x;
}

void main (void)
{
    vec3   p = 10.0 * vec3 ( tex, 0.333 );
    vec3    clr = voronoi ( p );
    //vec3    clr = hash2 ( 7.0 * vec3 ( tex, 0.12432352 ) );

//clr.r = smoothVoronoi ( p, 6 ).r;
clr.r = voronoise ( 2*p.xy, 0.5, 0.2 );

//clr.r = sqr ( 1.0 - clr.r );
//clr.r = 0.3 + 7*(clr.y - clr.x);
//clr.r = sqr ( clr.x + clr.y - 1.0 * clr.x * clr.y );

    color = vec4 ( clr.r );
}
