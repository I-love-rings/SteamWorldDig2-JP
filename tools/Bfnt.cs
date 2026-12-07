using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Linq;
using System.Text;

namespace SwdJp
{
    public class Glyph
    {
        public uint Code;
        public float X, Y, W, H, XOff, YOff;
        public float Advance; // Dig 2 stores the advance as a float (Dig 1: uint)
    }

    public class Kern { public ushort A, B; public float Amount; }

    // SteamWorld Dig "bfnt" font file
    public class Bfnt
    {
        public ushort LineHeight;
        public uint Unknown; // bytes 6..9 (always 32 so far)
        public string Texture;
        public List<Glyph> Glyphs = new List<Glyph>();
        public List<Kern> Kerns = new List<Kern>();

        public static Bfnt Load(string path)
        {
            var b = File.ReadAllBytes(path);
            if (Encoding.ASCII.GetString(b, 0, 4) != "bfnt") throw new Exception("not bfnt: " + path);
            var f = new Bfnt();
            f.LineHeight = BitConverter.ToUInt16(b, 4);
            f.Unknown = BitConverter.ToUInt32(b, 6);
            int nl = BitConverter.ToUInt16(b, 10);
            f.Texture = Encoding.ASCII.GetString(b, 12, nl);
            int p = 12 + nl;
            int cnt = BitConverter.ToUInt16(b, p); p += 2;
            for (int i = 0; i < cnt; i++, p += 32)
            {
                f.Glyphs.Add(new Glyph {
                    Code = BitConverter.ToUInt32(b, p),
                    X = BitConverter.ToSingle(b, p + 4), Y = BitConverter.ToSingle(b, p + 8),
                    W = BitConverter.ToSingle(b, p + 12), H = BitConverter.ToSingle(b, p + 16),
                    XOff = BitConverter.ToSingle(b, p + 20), YOff = BitConverter.ToSingle(b, p + 24),
                    Advance = BitConverter.ToSingle(b, p + 28) });
            }
            int kc = (int)BitConverter.ToUInt32(b, p); p += 4;
            for (int i = 0; i < kc; i++, p += 8)
                f.Kerns.Add(new Kern { A = BitConverter.ToUInt16(b, p), B = BitConverter.ToUInt16(b, p + 2), Amount = BitConverter.ToSingle(b, p + 4) });
            if (p != b.Length) throw new Exception("trailing bytes in " + path);
            return f;
        }

        public void Save(string path)
        {
            if (Glyphs.Count > 65535) throw new Exception("too many glyphs");
            using (var ms = new MemoryStream())
            using (var w = new BinaryWriter(ms))
            {
                w.Write(Encoding.ASCII.GetBytes("bfnt"));
                w.Write(LineHeight); w.Write(Unknown);
                var tn = Encoding.ASCII.GetBytes(Texture);
                w.Write((ushort)tn.Length); w.Write(tn);
                w.Write((ushort)Glyphs.Count);
                foreach (var g in Glyphs.OrderBy(g => g.Code))
                {
                    w.Write(g.Code); w.Write(g.X); w.Write(g.Y); w.Write(g.W); w.Write(g.H);
                    w.Write(g.XOff); w.Write(g.YOff); w.Write(g.Advance);
                }
                w.Write((uint)Kerns.Count);
                foreach (var k in Kerns) { w.Write(k.A); w.Write(k.B); w.Write(k.Amount); }
                File.WriteAllBytes(path, ms.ToArray());
            }
        }

        public Glyph Find(uint c) { return Glyphs.FirstOrDefault(g => g.Code == c); }
    }

    public class Style
    {
        public Color Fill = Color.White;
        public Color Shadow = Color.FromArgb(0, 0, 0, 0);
        public int ShadowDX = 0, ShadowDY = 0;
        public Color Outline = Color.FromArgb(0, 0, 0, 0);
        public float OutlineWidth = 0;
        public float SizeScale = 1.0f; // multiplier on reference height
        public bool Bold = false;
        public Color Glow = Color.FromArgb(0, 0, 0, 0); // soft halo; alpha = strength of each ring
        public int GlowRadius = 0;
    }

    public static class Builder
    {
        static bool IsLight(Color c) { return (c.R * 299 + c.G * 587 + c.B * 114) / 1000 > 128; }

        // Guess a fill color: average of the most common bright (or dark) opaque pixels of the ref glyphs
        public static Color GuessFill(Bitmap atlas, Bfnt f, string refChars, out bool dark)
        {
            long n = 0; long lr = 0, lg = 0, lb = 0, ln = 0; long dr = 0, dg = 0, db = 0, dn = 0;
            foreach (char ch in refChars)
            {
                var gl = f.Find(ch); if (gl == null) continue;
                for (int y = (int)gl.Y; y < (int)(gl.Y + gl.H); y++)
                    for (int x = (int)gl.X; x < (int)(gl.X + gl.W); x++)
                    {
                        var c = atlas.GetPixel(x, y);
                        if (c.A < 250) continue;
                        n++;
                        if (IsLight(c)) { lr += c.R; lg += c.G; lb += c.B; ln++; } else { dr += c.R; dg += c.G; db += c.B; dn++; }
                    }
            }
            dark = ln < dn * 0.5;
            if (!dark && ln > 0) return Color.FromArgb((int)(lr / ln), (int)(lg / ln), (int)(lb / ln));
            if (dn > 0) return Color.FromArgb((int)(dr / dn), (int)(dg / dn), (int)(db / dn));
            return Color.White;
        }

        // Rows (font-relative, i.e. YOff-based) of the topmost and bottommost pixels of glyph `code`
        // whose colour is close to `fill`: the glyph body without outline, shadow or glow.
        public static int[] MeasureBody(Bitmap atlas, Bfnt f, uint code, Color fill)
        {
            var gl = f.Find(code); if (gl == null) throw new Exception("glyph " + code + " not found");
            int top = -1, bottom = -1;
            for (int y = (int)gl.Y; y < (int)(gl.Y + gl.H); y++)
            {
                int hits = 0;
                for (int x = (int)gl.X; x < (int)(gl.X + gl.W); x++)
                {
                    var c = atlas.GetPixel(x, y);
                    if (c.A < 200) continue;
                    int d = Math.Abs(c.R - fill.R) + Math.Abs(c.G - fill.G) + Math.Abs(c.B - fill.B);
                    if (d < 90) hits++;
                }
                if (hits >= 2) { if (top < 0) top = y; bottom = y; }
            }
            if (top < 0) throw new Exception("no body pixels in glyph " + code);
            return new[] { (int)(gl.YOff + top - gl.Y), (int)(gl.YOff + bottom - gl.Y) };
        }

        static PrivateFontCollection pfc;

        // "path\to\font.ttf|Family Name" loads a font file; otherwise an installed family name
        public static FontFamily ResolveFamily(string spec)
        {
            var parts = spec.Split('|');
            if (parts.Length == 2 && File.Exists(parts[0]))
            {
                if (pfc == null) pfc = new PrivateFontCollection();
                pfc.AddFontFile(parts[0]);
                // GDI+ reports the family name in the UI language (e.g. "BIZ UDPゴシック"
                // on Japanese Windows), so compare against the English name too.
                var names = new List<string>();
                foreach (var f in pfc.Families)
                {
                    string en = f.GetName(0x0409);
                    if (f.Name == parts[1] || en == parts[1]) return f;
                    names.Add(f.Name + " / " + en);
                }
                if (pfc.Families.Length == 1) return pfc.Families[0];
                throw new Exception("font family '" + parts[1] + "' not found in " + parts[0] + " (found: " + string.Join(", ", names) + ")");
            }
            return new FontFamily(parts[parts.Length - 1]);
        }

        public class Rendered { public uint Code; public Bitmap Bmp; public int XOff, YOff, Advance; }

        // Render a set of chars with given font family
        public static List<Rendered> Render(string family, float emPx, Style st, IEnumerable<uint> codes)
        {
            var list = new List<Rendered>();
            var ff = ResolveFamily(family);
            var fs = st.Bold && ff.IsStyleAvailable(FontStyle.Bold) ? FontStyle.Bold : FontStyle.Regular;
            float ascent = emPx * ff.GetCellAscent(fs) / ff.GetEmHeight(fs);
            int cell = (int)Math.Ceiling(emPx * 2) + 8;
            int ox = 4, baseY = 4 + (int)Math.Ceiling(ascent);
            using (var font = new Font(ff, emPx, fs, GraphicsUnit.Pixel))
            using (var mbmp = new Bitmap(1, 1))
            using (var mg = Graphics.FromImage(mbmp))
            {
                var sf = StringFormat.GenericTypographic;
                sf.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces;
                foreach (var code in codes)
                {
                    string s = char.ConvertFromUtf32((int)code);
                    float adv = mg.MeasureString(s, font, 10000, sf).Width;
                    var bmp = new Bitmap(cell, cell, PixelFormat.Format32bppArgb);
                    using (var g = Graphics.FromImage(bmp))
                    using (var path = new GraphicsPath())
                    {
                        g.SmoothingMode = SmoothingMode.AntiAlias;
                        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        g.Clear(Color.Transparent);
                        path.AddString(s, ff, (int)fs, emPx, new PointF(ox, baseY - ascent), sf);
                        if (st.Glow.A > 0 && st.GlowRadius > 0)
                        {
                            for (int gr = st.GlowRadius; gr >= 1; gr--)
                                using (var pen = new Pen(st.Glow, gr * 2) { LineJoin = LineJoin.Round }) g.DrawPath(pen, path);
                        }
                        if (st.Shadow.A > 0)
                        {
                            using (var p2 = (GraphicsPath)path.Clone())
                            {
                                var m = new Matrix(); m.Translate(st.ShadowDX, st.ShadowDY); p2.Transform(m);
                                if (st.OutlineWidth > 0) using (var pen = new Pen(st.Shadow, st.OutlineWidth * 2) { LineJoin = LineJoin.Round }) g.DrawPath(pen, p2);
                                using (var br = new SolidBrush(st.Shadow)) g.FillPath(br, p2);
                            }
                        }
                        if (st.Outline.A > 0 && st.OutlineWidth > 0)
                            using (var pen = new Pen(st.Outline, st.OutlineWidth * 2) { LineJoin = LineJoin.Round }) g.DrawPath(pen, path);
                        using (var br = new SolidBrush(st.Fill)) g.FillPath(br, path);
                    }
                    // tight crop
                    int minX = cell, minY = cell, maxX = -1, maxY = -1;
                    var bd = bmp.LockBits(new Rectangle(0, 0, cell, cell), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                    var px = new byte[bd.Stride * cell];
                    System.Runtime.InteropServices.Marshal.Copy(bd.Scan0, px, 0, px.Length);
                    bmp.UnlockBits(bd);
                    for (int y = 0; y < cell; y++) for (int x = 0; x < cell; x++)
                        if (px[y * bd.Stride + x * 4 + 3] > 0) { if (x < minX) minX = x; if (x > maxX) maxX = x; if (y < minY) minY = y; if (y > maxY) maxY = y; }
                    var r = new Rendered { Code = code, Advance = (int)Math.Round(adv) };
                    if (maxX < 0) { r.Bmp = null; r.XOff = 0; r.YOff = 0; bmp.Dispose(); }
                    else
                    {
                        r.Bmp = bmp.Clone(new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1), PixelFormat.Format32bppArgb);
                        r.XOff = minX - ox; r.YOff = minY - baseY; // relative to baseline
                        bmp.Dispose();
                    }
                    list.Add(r);
                }
            }
            return list;
        }

        // Repaint the Italian flag sprite (green/white/red cloth) as the Japanese flag, keeping
        // the cloth shading, torn edges and outline. maskRect = untoggled sprite used to tell
        // cloth pixels from the red "toggled" outline.
        public static void PaintJapanFlag(Bitmap atlas, Rectangle rect, Rectangle maskRect)
        {
            Color white = Color.FromArgb(245, 245, 242), red = Color.FromArgb(188, 0, 45);
            // cloth bounds from the mask sprite
            int minX = int.MaxValue, maxX = -1, minY = int.MaxValue, maxY = -1;
            for (int y = 0; y < maskRect.Height; y++) for (int x = 0; x < maskRect.Width; x++)
                if (IsCloth(atlas.GetPixel(maskRect.X + x, maskRect.Y + y))) { minX = Math.Min(minX, x); maxX = Math.Max(maxX, x); minY = Math.Min(minY, y); maxY = Math.Max(maxY, y); }
            if (maxX < 0) throw new Exception("flag cloth not found");
            float cx = (minX + maxX) / 2f, cy = (minY + maxY) / 2f, r = (maxY - minY) * 0.3f, w = maxX - minX + 1;
            // per-band average colour of this sprite (states differ in brightness)
            // (median luminance per band = the plain stripe colour, ignoring dirt and highlights)
            var lums = new List<float>[] { new List<float>(), new List<float>(), new List<float>() };
            for (int y = 0; y < Math.Min(rect.Height, maskRect.Height); y++) for (int x = 0; x < Math.Min(rect.Width, maskRect.Width); x++)
            {
                if (!IsCloth(atlas.GetPixel(maskRect.X + x, maskRect.Y + y))) continue;
                var c = atlas.GetPixel(rect.X + x, rect.Y + y);
                int band = Math.Min(2, Math.Max(0, (int)((x - minX) * 3 / w)));
                lums[band].Add(c.R * 0.299f + c.G * 0.587f + c.B * 0.114f);
            }
            var med = new float[3];
            for (int i = 0; i < 3; i++)
            {
                if (lums[i].Count == 0) { med[i] = 1; continue; }
                lums[i].Sort(); med[i] = Math.Max(1, lums[i][lums[i].Count / 2]);
            }
            for (int y = 0; y < rect.Height; y++) for (int x = 0; x < rect.Width; x++)
            {
                if (x >= maskRect.Width || y >= maskRect.Height) continue;
                var m = atlas.GetPixel(maskRect.X + x, maskRect.Y + y);
                if (!IsCloth(m)) continue;
                var c = atlas.GetPixel(rect.X + x, rect.Y + y);
                // keep the cream "check mark" of the selected states as it is
                if (c.R > 180 && c.G > 150 && c.B < c.G - 25 && c.G > c.B + 25) continue;
                int band = Math.Min(2, Math.Max(0, (int)((x - minX) * 3 / w)));
                // shading factor: luminance relative to the band's plain colour
                float lc = c.R * 0.299f + c.G * 0.587f + c.B * 0.114f;
                float f = Math.Min(1.3f, lc / med[band]);
                float dx = x - cx, dy = y - cy;
                var nb = dx * dx + dy * dy <= r * r ? red : white;
                atlas.SetPixel(rect.X + x, rect.Y + y, Color.FromArgb(c.A,
                    Clamp(nb.R * f), Clamp(nb.G * f), Clamp(nb.B * f)));
            }
        }

        static bool IsCloth(Color c)
        {
            if (c.A < 200) return false;
            float l = c.R * 0.299f + c.G * 0.587f + c.B * 0.114f;
            return l > 45; // black outline is excluded
        }

        static int Clamp(float v) { return v < 0 ? 0 : v > 255 ? 255 : (int)v; }

        static int Pow2(int v) { int p = 1; while (p < v) p <<= 1; return p; }

        // Merge rendered glyphs into font. baselineY = original baseline offset (yoff+h of 'H' minus shadow).
        public static void Merge(Bfnt f, Bitmap orig, List<Rendered> glyphs, float baselineY, int atlasWidth, string outPng)
        {
            if (atlasWidth <= 0)
            {
                // choose the smallest power-of-two width whose packed height fits within that width (max 8192)
                foreach (int w in new[] { 1024, 2048, 4096, 8192 })
                {
                    if (w < orig.Width) continue;
                    if (PackHeight(orig, glyphs, w) <= w) { atlasWidth = w; break; }
                }
                if (atlasWidth <= 0) throw new Exception("glyphs do not fit in 8192x8192");
            }
            MergeAt(f, orig, glyphs, baselineY, atlasWidth, outPng);
        }

        static int PackHeight(Bitmap orig, List<Rendered> glyphs, int atlasWidth)
        {
            int pad = 2, x = pad, y = orig.Height + pad, rowH = 0;
            foreach (var r in glyphs)
            {
                if (r.Bmp == null) continue;
                if (x + r.Bmp.Width + pad > atlasWidth) { x = pad; y += rowH + pad; rowH = 0; }
                x += r.Bmp.Width + pad; rowH = Math.Max(rowH, r.Bmp.Height);
            }
            return Pow2(y + rowH + pad);
        }

        static void MergeAt(Bfnt f, Bitmap orig, List<Rendered> glyphs, float baselineY, int atlasWidth, string outPng)
        {
            int pad = 2;
            // place below original content
            int x = pad, y = orig.Height + pad, rowH = 0;
            var placed = new List<Tuple<Rendered, int, int>>();
            foreach (var r in glyphs)
            {
                if (r.Bmp == null) { placed.Add(Tuple.Create(r, 0, 0)); continue; }
                if (x + r.Bmp.Width + pad > atlasWidth) { x = pad; y += rowH + pad; rowH = 0; }
                placed.Add(Tuple.Create(r, x, y));
                x += r.Bmp.Width + pad; rowH = Math.Max(rowH, r.Bmp.Height);
            }
            int needH = y + rowH + pad;
            int W = Pow2(Math.Max(atlasWidth, orig.Width)), H = Pow2(needH);
            using (var atlas = new Bitmap(W, H, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(atlas))
                {
                    g.Clear(Color.Transparent);
                    g.CompositingMode = CompositingMode.SourceCopy;
                    g.DrawImageUnscaled(orig, 0, 0);
                    foreach (var t in placed) if (t.Item1.Bmp != null) g.DrawImageUnscaled(t.Item1.Bmp, t.Item2, t.Item3);
                }
                atlas.Save(outPng, ImageFormat.Png);
            }
            foreach (var t in placed)
            {
                var r = t.Item1;
                f.Glyphs.RemoveAll(gg => gg.Code == r.Code);
                f.Glyphs.Add(new Glyph {
                    Code = r.Code, X = t.Item2, Y = t.Item3,
                    W = r.Bmp == null ? 0 : r.Bmp.Width, H = r.Bmp == null ? 0 : r.Bmp.Height,
                    XOff = r.XOff, YOff = baselineY + r.YOff, Advance = Math.Max(1, r.Advance) });
            }
        }
    }
}
