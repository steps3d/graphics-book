-- vertex

#version 330 core

layout(location = 0) in vec3 pos;
layout(location = 2) in vec3 normal;

uniform mat4 proj;
uniform mat4 mv;
uniform mat3 nm;
uniform vec3 lightDir;

out vec3 p;
out vec3 l;
out vec3 n;

out vec2 tex;

void main(void)
{
	vec4 pt = mv * vec4 ( pos, 1.0 );

	p  = pos;
	n  = normal;        //normalize ( nm * normal );
	l  = normalize ( lightDir );
	//v  = normalize ( eye   - p.xyz );

	gl_Position  = proj * pt;
}

-- fragment

#version 330 core

uniform float     time;

in  vec3 p;
out vec4 color;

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
	//uvec3 v = uvec3 ( p * 1664525u ) + uvec3 ( 1013904223u );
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

float random ( inout uint state )
{
    const float invMaxInt = 1.0 / 16777216.0;

    uint result = lcg_xs_24 ( state );
    
    return float ( result ) * invMaxInt;
}

uint genSeed ( in vec3 p, in float scale )
{
    uint seed = uint (p.x ) + uint ( p.y * scale ) + uint ( p.z * scale * scale );

        // several iterations can be run to further decorrelate threads
    for ( int i = 0; i < 3; i ++ )
    {
        seed = seed * 2654435761u + 1692572869u;
        seed = seed ^ (seed >> 18);
    }

    return seed;
}

float hash2 ( in vec3 p )
{
    uint seed = genSeed ( p, 1.126123 );

    //seed = lcg_xs_24 ( seed );
    //seed = lcg_xs_24 ( seed );
    //seed = lcg_xs_24 ( seed );

    return random ( seed );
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

          r += 0.07 * sin ( time + 3.2831 * r );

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

void main (void)
{
    vec3    clr = voronoi ( 3.0 * p );
    
    color = vec4 ( clr.r );
}
