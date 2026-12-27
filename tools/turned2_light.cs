// Turned (3D, id turned2): the light tracer. Compiled and started by tools/turned2_light.py (the C# compiler that is part of Windows).
//   turned2_light.exe <geo> <out> <nx> <ny> <nz> <lo x y z> <cell> <rays> <passes> <threads> <indoor 0/1> <albedo file> <lamp file>
// For every point of a grid over the place it works out what light arrives there, and from which side:
//   L  the lamps and the lit windows, with their shadows, and what walls and ground throw back (bounce)
//   S  the sky (outside) or the windows' daylight (inside), the same way
//   B  the bounced part of L alone (the higher picture levels have real lamps for the rest)
// Each is a colour (light from all round, r0) and a vector (r1: towards the light; as long as r0 is bright when all of it comes
// from one side). Written as f32: Lrgb Lxyz Srgb Sxyz Brgb Bxyz for x, then z, then y.
using System;
using System.IO;
using System.Threading;
using System.Diagnostics;
using System.Globalization;
using System.Runtime.InteropServices;

unsafe class T
{
    static float* TRI, NB; static int* NL, NC, ORD; static byte* KIND;     // the same arrays, pinned: a third faster to walk
    static void* Pin(object o) { return (void*)GCHandle.Alloc(o, GCHandleType.Pinned).AddrOfPinnedObject(); }
    static float[] px, tri;          // tri: v0(3) e1(3) e2(3) n(3) = 12 a triangle
    static byte[] kind, lit;
    static float[] alb;              // 3 a triangle
    static float[] nb;               // 6 a node
    static int[] nl, nc;             // left child / first triangle, count (0 = inner)
    static int[] order;
    static int nodes;
    static int nx, ny, nz, rays, passes, threads;
    static float lx, ly, lz, cell;
    static bool indoor;
    static float[] dir;
    static float[] lamp;             // x y z r g b range day
    static int lamps;
    static float[] direct, cur, next;   // 12 a cell: L0 L1 S0 S1
    static bool[] ok, need;          // in the open; close enough to something that anybody ever asks for it

    static float F(string s) { return float.Parse(s, CultureInfo.InvariantCulture); }

    static void Main(string[] a)
    {
        Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.Normal;
        var clock = Stopwatch.StartNew();
        nx = int.Parse(a[2]); ny = int.Parse(a[3]); nz = int.Parse(a[4]);
        lx = F(a[5]); ly = F(a[6]); lz = F(a[7]); cell = F(a[8]);
        rays = int.Parse(a[9]); passes = int.Parse(a[10]); threads = int.Parse(a[11]); indoor = a[12] == "1";
        var layer = new float[256 * 3];
        { int i = 0; foreach (var w in File.ReadAllText(a[13]).Split(new[] { ' ', '\n', '\r' }, StringSplitOptions.RemoveEmptyEntries)) layer[i++] = F(w); }
        { var w = File.ReadAllText(a[14]).Split(new[] { ' ', '\n', '\r' }, StringSplitOptions.RemoveEmptyEntries); lamp = new float[w.Length]; for (int i = 0; i < w.Length; i++) lamp[i] = F(w[i]); lamps = lamp.Length / 8; }
        Load(a[0], layer);
        int n = kind.Length;
        order = new int[n]; for (int i = 0; i < n; i++) order[i] = i;
        nb = new float[n * 12 + 12]; nl = new int[n * 2 + 2]; nc = new int[n * 2 + 2];
        nodes = 1; Build(0, 0, n, 0);
        TRI = (float*)Pin(tri); NB = (float*)Pin(nb); NL = (int*)Pin(nl); NC = (int*)Pin(nc); ORD = (int*)Pin(order); KIND = (byte*)Pin(kind);
        Console.WriteLine("  tree " + clock.ElapsedMilliseconds + " ms");
        dir = new float[rays * 3];
        for (int i = 0; i < rays; i++)
        {
            double y = 1 - 2 * (i + 0.5) / rays, r = Math.Sqrt(1 - y * y), f = i * 2.399963229728653;
            dir[i * 3] = (float)(Math.Cos(f) * r); dir[i * 3 + 1] = (float)y; dir[i * 3 + 2] = (float)(Math.Sin(f) * r);
        }
        int cells = nx * ny * nz;
        direct = new float[cells * 12]; cur = new float[cells * 12]; next = new float[cells * 12]; ok = new bool[cells]; Need();
        Run(Direct);
        int good = 0; for (int i = 0; i < cells; i++) if (ok[i]) good++;
        Console.WriteLine("  lamps " + clock.ElapsedMilliseconds + " ms, " + good + " of " + cells + " points in the open");
        Array.Copy(direct, cur, cur.Length);
        Fill(cur, 2);
        for (int p = 0; p < passes; p++)
        {
            Run(Bounce);
            for (int i = 0; i < cur.Length; i++) cur[i] = direct[i] + next[i];
            Fill(cur, p == passes - 1 ? 6 : 2);
            Console.WriteLine("  bounce " + (p + 1) + " " + clock.ElapsedMilliseconds + " ms, processor time " + (int)Process.GetCurrentProcess().TotalProcessorTime.TotalMilliseconds + " ms");
        }
        Fill(next, 6);
        using (var o = new BinaryWriter(File.Create(a[1])))
        {
            var b = new byte[cells * 18 * 4];
            var one = new float[18];
            for (int i = 0; i < cells; i++)
            {
                Array.Copy(cur, i * 12, one, 0, 12); Array.Copy(next, i * 12, one, 12, 6);
                Buffer.BlockCopy(one, 0, b, i * 72, 72);
            }
            o.Write(b);
        }
    }

    static void Load(string path, float[] layer)
    {
        var d = File.ReadAllBytes(path);
        int nv = BitConverter.ToInt32(d, 0), nt = BitConverter.ToInt32(d, 4);
        var v = new float[nv * 3]; Buffer.BlockCopy(d, 8, v, 0, nv * 12);
        var ix = new int[nt * 3]; Buffer.BlockCopy(d, 8 + nv * 12, ix, 0, nt * 12);
        int at = 8 + nv * 12 + nt * 12;
        tri = new float[nt * 12]; kind = new byte[nt]; lit = new byte[nt]; alb = new float[nt * 3];
        for (int i = 0; i < nt; i++)
        {
            int p = ix[i * 3] * 3, q = ix[i * 3 + 1] * 3, r = ix[i * 3 + 2] * 3, t = i * 12;
            for (int k = 0; k < 3; k++) { tri[t + k] = v[p + k]; tri[t + 3 + k] = v[q + k] - v[p + k]; tri[t + 6 + k] = v[r + k] - v[p + k]; }
            // Godot's front faces wind clockwise: the outward side is e2 x e1
            float cx = tri[t + 7] * tri[t + 5] - tri[t + 8] * tri[t + 4], cy = tri[t + 8] * tri[t + 3] - tri[t + 6] * tri[t + 5], cz = tri[t + 6] * tri[t + 4] - tri[t + 7] * tri[t + 3];
            float l = (float)Math.Sqrt(cx * cx + cy * cy + cz * cz) + 1e-20f;
            tri[t + 9] = cx / l; tri[t + 10] = cy / l; tri[t + 11] = cz / l;
            int e = at + i * 6;
            kind[i] = d[e + 4]; lit[i] = d[e + 5];
            for (int k = 0; k < 3; k++)
            {
                float tint = d[e + k] / 100f;
                if (kind[i] == 0) alb[i * 3 + k] = Math.Min(0.80f, layer[d[e + 3] * 3 + k] * (float)Math.Pow(tint, 1.75));
                else if (kind[i] == 1) alb[i * 3 + k] = Math.Min(0.6f, 0.45f * (float)Math.Pow(tint, 2.2));
                else alb[i * 3 + k] = kind[i] == 3 ? 0.16f : 0.03f;
            }
        }
    }

    /// Only points next to a surface, or as high as people are over it, are worth tracing.
    static void Need()
    {
        need = new bool[nx * ny * nz]; int up = Math.Max(1, (int)Math.Ceiling(1.9f / cell));
        for (int i = 0; i < kind.Length; i++)
        {
            if (kind[i] == 1) continue;
            float[] a = new float[3], b = new float[3];
            for (int k = 0; k < 3; k++) { float p = tri[i * 12 + k], q = p + tri[i * 12 + 3 + k], r = p + tri[i * 12 + 6 + k]; a[k] = Math.Min(p, Math.Min(q, r)); b[k] = Math.Max(p, Math.Max(q, r)); }
            int x0 = Math.Max(0, (int)Math.Floor((a[0] - lx) / cell - 1.2f)), x1 = Math.Min(nx - 1, (int)Math.Ceiling((b[0] - lx) / cell + 0.2f));
            int y0 = Math.Max(0, (int)Math.Floor((a[1] - ly) / cell - 1.2f)), y1 = Math.Min(ny - 1, (int)Math.Ceiling((b[1] - ly) / cell + 0.2f) + (tri[i * 12 + 10] > 0.6f ? up : 0));
            int z0 = Math.Max(0, (int)Math.Floor((a[2] - lz) / cell - 1.2f)), z1 = Math.Min(nz - 1, (int)Math.Ceiling((b[2] - lz) / cell + 0.2f));
            // a big slanting piece: only the points near its plane
            bool slant = (x1 - x0) * (y1 - y0) * (z1 - z0) > 200; float near = cell * 2.3f;
            for (int y = y0; y <= y1; y++) for (int z = z0; z <= z1; z++) for (int x = x0; x <= x1; x++)
            {
                if (slant) { float d = (lx + (x + 0.5f) * cell - tri[i * 12]) * tri[i * 12 + 9] + (ly + (y + 0.5f) * cell - tri[i * 12 + 1]) * tri[i * 12 + 10] + (lz + (z + 0.5f) * cell - tri[i * 12 + 2]) * tri[i * 12 + 11]; if (d < -near || d > near + (tri[i * 12 + 10] > 0.6f ? 1.9f : 0)) continue; }
                need[(y * nz + z) * nx + x] = true;
            }
        }
        int n = 0; foreach (var b in need) if (b) n++; Console.WriteLine("  " + n + " points near something");
    }

    static float C(int t, int ax) { return tri[t * 12 + ax] + (tri[t * 12 + 3 + ax] + tri[t * 12 + 6 + ax]) / 3f; }

    static void Build(int node, int from, int count, int depth)
    {
        int b = node * 6;
        for (int k = 0; k < 3; k++) { nb[b + k] = 1e30f; nb[b + 3 + k] = -1e30f; }
        float[] c0 = { 1e30f, 1e30f, 1e30f }, c1 = { -1e30f, -1e30f, -1e30f };
        for (int i = from; i < from + count; i++)
        {
            int t = order[i] * 12;
            for (int k = 0; k < 3; k++)
            {
                float p = tri[t + k], q = p + tri[t + 3 + k], r = p + tri[t + 6 + k];
                nb[b + k] = Math.Min(nb[b + k], Math.Min(p, Math.Min(q, r))); nb[b + 3 + k] = Math.Max(nb[b + 3 + k], Math.Max(p, Math.Max(q, r)));
                float m = (p + q + r) / 3f; c0[k] = Math.Min(c0[k], m); c1[k] = Math.Max(c1[k], m);
            }
        }
        if (count <= 4 || depth > 50) { nl[node] = from; nc[node] = count; return; }
        // the cheapest of 12 cuts along the longest side of the middles
        int ax = 0; for (int k = 1; k < 3; k++) if (c1[k] - c0[k] > c1[ax] - c0[ax]) ax = k;
        float w = c1[ax] - c0[ax];
        if (w < 1e-6f) { nl[node] = from; nc[node] = count; return; }
        const int B = 12;
        var cn = new int[B]; var bb = new float[B * 6];
        for (int i = 0; i < B; i++) for (int k = 0; k < 3; k++) { bb[i * 6 + k] = 1e30f; bb[i * 6 + 3 + k] = -1e30f; }
        for (int i = from; i < from + count; i++)
        {
            int t = order[i] * 12; int j = Math.Min(B - 1, (int)((C(order[i], ax) - c0[ax]) / w * B)); cn[j]++;
            for (int k = 0; k < 3; k++)
            {
                float p = tri[t + k], q = p + tri[t + 3 + k], r = p + tri[t + 6 + k];
                bb[j * 6 + k] = Math.Min(bb[j * 6 + k], Math.Min(p, Math.Min(q, r))); bb[j * 6 + 3 + k] = Math.Max(bb[j * 6 + 3 + k], Math.Max(p, Math.Max(q, r)));
            }
        }
        float best = 1e30f; int cut = -1;
        for (int c = 1; c < B; c++)
        {
            int na = 0, nd = 0; float s = Side(bb, 0, c, cn, ref na) * na + Side(bb, c, B, cn, ref nd) * nd;
            if (na > 0 && nd > 0 && s < best) { best = s; cut = c; }
        }
        if (cut < 0) { nl[node] = from; nc[node] = count; return; }
        int lo = from, hi = from + count - 1;
        while (lo <= hi)
        {
            int j = Math.Min(B - 1, (int)((C(order[lo], ax) - c0[ax]) / w * B));
            if (j < cut) lo++; else { int s = order[lo]; order[lo] = order[hi]; order[hi] = s; hi--; }
        }
        int left = nodes; nodes += 2;
        nl[node] = left; nc[node] = 0;
        Build(left, from, lo - from, depth + 1); Build(left + 1, lo, from + count - lo, depth + 1);
    }

    static float Side(float[] bb, int a, int b, int[] cn, ref int n)
    {
        float[] q = { 1e30f, 1e30f, 1e30f, -1e30f, -1e30f, -1e30f };
        for (int i = a; i < b; i++) { if (cn[i] == 0) continue; n += cn[i]; for (int k = 0; k < 3; k++) { q[k] = Math.Min(q[k], bb[i * 6 + k]); q[k + 3] = Math.Max(q[k + 3], bb[i * 6 + 3 + k]); } }
        if (n == 0) return 0;
        float x = q[3] - q[0], y = q[4] - q[1], z = q[5] - q[2]; return x * y + y * z + z * x;
    }

    /// The nearest triangle on the way (-1 none). any: the first that is found will do. Leaves let half of the rays through, greenhouse glass most.
    static int Trace(int[] stack, float ox, float oy, float oz, float dx, float dy, float dz, float far, bool any, int seed, out float at)
    {
        float ix = 1f / (Math.Abs(dx) < 1e-9f ? 1e-9f : dx), iy = 1f / (Math.Abs(dy) < 1e-9f ? 1e-9f : dy), iz = 1f / (Math.Abs(dz) < 1e-9f ? 1e-9f : dz);
        int sp = 0, hit = -1; stack[sp++] = 0; at = far;
        while (sp > 0)
        {
            int nd = stack[--sp], b = nd * 6;
            float t1 = (NB[b] - ox) * ix, t2 = (NB[b + 3] - ox) * ix;
            float n = t1 < t2 ? t1 : t2, f = t1 < t2 ? t2 : t1;
            t1 = (NB[b + 1] - oy) * iy; t2 = (NB[b + 4] - oy) * iy;
            if (t1 > t2) { float s = t1; t1 = t2; t2 = s; } if (t1 > n) n = t1; if (t2 < f) f = t2;
            t1 = (NB[b + 2] - oz) * iz; t2 = (NB[b + 5] - oz) * iz;
            if (t1 > t2) { float s = t1; t1 = t2; t2 = s; } if (t1 > n) n = t1; if (t2 < f) f = t2;
            if (f < 0 || n > f || n > at) continue;
            int c = NC[nd];
            if (c == 0)
            {
                int l = NL[nd];
                // the nearer child is looked at first
                float m1 = (NB[l * 6] + NB[l * 6 + 3] - 2 * ox) * dx + (NB[l * 6 + 1] + NB[l * 6 + 4] - 2 * oy) * dy + (NB[l * 6 + 2] + NB[l * 6 + 5] - 2 * oz) * dz;
                int r = l + 1;
                float m2 = (NB[r * 6] + NB[r * 6 + 3] - 2 * ox) * dx + (NB[r * 6 + 1] + NB[r * 6 + 4] - 2 * oy) * dy + (NB[r * 6 + 2] + NB[r * 6 + 5] - 2 * oz) * dz;
                if (m1 < m2) { stack[sp++] = r; stack[sp++] = l; } else { stack[sp++] = l; stack[sp++] = r; }
                continue;
            }
            for (int i = NL[nd]; i < NL[nd] + c; i++)
            {
                int q = ORD[i], t = q * 12;
                float ax = TRI[t + 3], ay = TRI[t + 4], az = TRI[t + 5], bx = TRI[t + 6], by = TRI[t + 7], bz = TRI[t + 8];
                float hx = dy * bz - dz * by, hy = dz * bx - dx * bz, hz = dx * by - dy * bx;
                float det = ax * hx + ay * hy + az * hz; if (det > -1e-12f && det < 1e-12f) continue;
                float inv = 1f / det, sx = ox - TRI[t], sy = oy - TRI[t + 1], sz = oz - TRI[t + 2];
                float u = (sx * hx + sy * hy + sz * hz) * inv; if (u < 0 || u > 1) continue;
                float gx = sy * az - sz * ay, gy = sz * ax - sx * az, gz = sx * ay - sy * ax;
                float v = (dx * gx + dy * gy + dz * gz) * inv; if (v < 0 || u + v > 1) continue;
                float d = (bx * gx + by * gy + bz * gz) * inv; if (d < 1e-4f || d >= at) continue;
                if (KIND[q] == 1 || KIND[q] == 3)
                {
                    uint h = (uint)(q * 73856093 ^ seed * 19349663); h ^= h >> 13; h *= 1274126177; h ^= h >> 16;
                    if ((h & 1023) < (KIND[q] == 1 ? 520 : 800)) continue;
                }
                at = d; hit = q; if (any) return hit;
            }
        }
        return hit;
    }

    delegate void Work(int z0, int z1, int[] stack);

    static int turn;
    static void Run(Work w)
    {
        turn = -1; var th = new Thread[threads];
        for (int i = 0; i < threads; i++) { th[i] = new Thread(delegate() { var s = new int[128]; int j; while ((j = Interlocked.Increment(ref turn)) < ny * nz) w(j, j + 1, s); }); th[i].Start(); }
        foreach (var t in th) t.Join();
    }

    /// Lamps seen from every point; also: is the point in the open, or inside a wall (it sees the backs of things)?
    static void Direct(int j0, int j1, int[] st)
    {
        for (int j = j0; j < j1; j++) for (int x = 0; x < nx; x++)
        {
            int c = (j * nx + x) * 12; float t;
            float ox = lx + (x + 0.5f) * cell, oz = lz + (j % nz + 0.5f) * cell, oy = ly + (j / nz + 0.5f) * cell;
            if (!need[j * nx + x]) continue;
            int back = 0, away = 0;
            for (int i = 0; i < 24; i++)
            {
                int k = i * rays / 24 * 3; int h = Trace(st, ox, oy, oz, dir[k], dir[k + 1], dir[k + 2], 200f, false, i, out t);
                if (h < 0) away++;
                if (h < 0 || kind[h] == 1 || kind[h] == 3) continue;
                if (dir[k] * tri[h * 12 + 9] + dir[k + 1] * tri[h * 12 + 10] + dir[k + 2] * tri[h * 12 + 11] > 0) back++;
            }
            if (back > (indoor ? 2 : 5) || indoor && away > 9) continue;       // (inside a wall; or outside the house, where the open sky would shine in through the paper)
            ok[j * nx + x] = true;
            for (int i = 0; i < lamps; i++)
            {
                int l = i * 8; float dx = lamp[l] - ox, dy = lamp[l + 1] - oy, dz = lamp[l + 2] - oz;
                float d = (float)Math.Sqrt(dx * dx + dy * dy + dz * dz), r = lamp[l + 6]; if (d >= r) continue;
                float w = d / r; w *= w; w *= w; w = 1 - w; w = w * w * (float)Math.Pow(Math.Max(d, 0.35f), -1.25);
                int free = 0; const int M = 6; float soft = lamp[l + 7] > 0.5f ? 0.35f : 0.10f;
                for (int q = 0; q < M; q++)
                {
                    int k = q * rays / M * 3;
                    float ex = dx + dir[k] * soft, ey = dy + dir[k + 1] * soft, ez = dz + dir[k + 2] * soft; float e = (float)Math.Sqrt(ex * ex + ey * ey + ez * ez);
                    if (e < 0.45f || Trace(st, ox, oy, oz, ex / e, ey / e, ez / e, e - 0.42f, true, q, out t) < 0) free++;      // (its own lantern does not stand in its light)
                }
                if (free == 0) continue;
                w *= (float)free / M * 0.25f; float inv = 1f / Math.Max(d, 0.01f);
                int o = lamp[l + 7] > 0.5f ? c + 6 : c; float lum = (lamp[l + 3] * 0.3f + lamp[l + 4] * 0.55f + lamp[l + 5] * 0.15f) * w;
                direct[o] += lamp[l + 3] * w; direct[o + 1] += lamp[l + 4] * w; direct[o + 2] += lamp[l + 5] * w;
                direct[o + 3] += dx * inv * lum; direct[o + 4] += dy * inv * lum; direct[o + 5] += dz * inv * lum;
            }
        }
    }

    /// The light on a surface at (x y z) that faces (nx ny nz), out of the grid as it is so far. o: 0 lamps, 6 sky.
    static void Light(float[] v, float x, float y, float z, float ax, float ay, float az, float[] e, float[] sum)
    {
        float fx = Math.Max(0, Math.Min(nx - 1.001f, (x - lx) / cell - 0.5f)), fy = Math.Max(0, Math.Min(ny - 1.001f, (y - ly) / cell - 0.5f)), fz = Math.Max(0, Math.Min(nz - 1.001f, (z - lz) / cell - 0.5f));
        int ix = (int)fx, iy = (int)fy, iz = (int)fz; fx -= ix; fy -= iy; fz -= iz;
        for (int k = 0; k < 12; k++) sum[k] = 0;
        for (int i = 0; i < 8; i++)
        {
            int cx = Math.Min(nx - 1, ix + (i & 1)), cz = Math.Min(nz - 1, iz + ((i >> 1) & 1)), cy = Math.Min(ny - 1, iy + (i >> 2));
            float w = ((i & 1) == 1 ? fx : 1 - fx) * ((i & 2) == 2 ? fz : 1 - fz) * ((i & 4) == 4 ? fy : 1 - fy); if (w <= 0) continue;
            int c = ((cy * nz + cz) * nx + cx) * 12; for (int k = 0; k < 12; k++) sum[k] += v[c + k] * w;
        }
        for (int o = 0; o < 12; o += 6)
        {
            float lum = sum[o] * 0.3f + sum[o + 1] * 0.55f + sum[o + 2] * 0.15f; float m = 0;
            if (lum > 1e-6f)
            {
                float len = (float)Math.Sqrt(sum[o + 3] * sum[o + 3] + sum[o + 4] * sum[o + 4] + sum[o + 5] * sum[o + 5]);
                float k = Math.Min(0.98f, len / lum), q = 0.5f + 0.5f * (sum[o + 3] * ax + sum[o + 4] * ay + sum[o + 5] * az) / Math.Max(len, 1e-9f);
                float p = 1 + 2 * k, a = (1 - k) / (1 + k); m = a + (1 - a) * (p + 1) * (float)Math.Pow(Math.Max(0, q), p);
            }
            for (int k = 0; k < 3; k++) e[o / 2 + k] = sum[o + k] * m;
        }
    }

    static void Bounce(int j0, int j1, int[] st)
    {
        var e = new float[6]; var s = new float[12]; var acc = new float[12];
        for (int j = j0; j < j1; j++) for (int x = 0; x < nx; x++)
        {
            int c = (j * nx + x) * 12; if (!ok[j * nx + x]) continue; float t;
            float ox = lx + (x + 0.5f) * cell, oz = lz + (j % nz + 0.5f) * cell, oy = ly + (j / nz + 0.5f) * cell;
            Array.Clear(acc, 0, 12);
            for (int i = 0; i < rays; i++)
            {
                float dx = dir[i * 3], dy = dir[i * 3 + 1], dz = dir[i * 3 + 2];
                int h = Trace(st, ox, oy, oz, dx, dy, dz, 200f, false, i, out t);
                float lr = 0, lg = 0, lb = 0, sr, sg, sb;
                if (h < 0) { sr = sg = sb = (dy > 0 ? 0.62f + 0.55f * dy : 0.10f) * (indoor ? 1.6f : 1f); }
                else
                {
                    float ax = tri[h * 12 + 9], ay = tri[h * 12 + 10], az = tri[h * 12 + 11];
                    if (ax * dx + ay * dy + az * dz > 0) { ax = -ax; ay = -ay; az = -az; }
                    float off = cell * 0.7f;
                    Light(cur, ox + dx * t + ax * off, oy + dy * t + ay * off, oz + dz * t + az * off, ax, ay, az, e, s);
                    float r = alb[h * 3], g = alb[h * 3 + 1], b = alb[h * 3 + 2];
                    lr = r * e[0]; lg = g * e[1]; lb = b * e[2]; sr = r * e[3]; sg = g * e[4]; sb = b * e[5];
                    if (kind[h] == 2) { if (lit[h] == 1) { lr += 1.05f; lg += 0.56f; lb += 0.22f; } sr += 0.05f; sg += 0.055f; sb += 0.06f; }
                }
                acc[0] += lr; acc[1] += lg; acc[2] += lb; float lum = lr * 0.3f + lg * 0.55f + lb * 0.15f; acc[3] += dx * lum; acc[4] += dy * lum; acc[5] += dz * lum;
                acc[6] += sr; acc[7] += sg; acc[8] += sb; lum = sr * 0.3f + sg * 0.55f + sb * 0.15f; acc[9] += dx * lum; acc[10] += dy * lum; acc[11] += dz * lum;
            }
            for (int k = 0; k < 12; k++) next[c + k] = acc[k] / rays;
        }
    }

    /// Points inside walls take the light of their neighbours, so that nothing dark bleeds through.
    static void Fill(float[] v, int times)
    {
        var have = (bool[])ok.Clone(); int cells = nx * ny * nz;
        for (int r = 0; r < times; r++)
        {
            var had = (bool[])have.Clone();
            for (int y = 0; y < ny; y++) for (int z = 0; z < nz; z++) for (int x = 0; x < nx; x++)
            {
                int i = (y * nz + z) * nx + x; if (had[i]) continue; int n = 0;
                for (int k = 0; k < 12; k++) v[i * 12 + k] = 0;
                for (int q = 0; q < 6; q++)
                {
                    int ax = x + (q == 0 ? 1 : q == 1 ? -1 : 0), ay = y + (q == 2 ? 1 : q == 3 ? -1 : 0), az = z + (q == 4 ? 1 : q == 5 ? -1 : 0);
                    if (ax < 0 || ay < 0 || az < 0 || ax >= nx || ay >= ny || az >= nz) continue;
                    int o = (ay * nz + az) * nx + ax; if (!had[o]) continue; n++;
                    for (int k = 0; k < 12; k++) v[i * 12 + k] += v[o * 12 + k];
                }
                if (n > 0) { for (int k = 0; k < 12; k++) v[i * 12 + k] /= n; have[i] = true; }
            }
        }
    }
}
