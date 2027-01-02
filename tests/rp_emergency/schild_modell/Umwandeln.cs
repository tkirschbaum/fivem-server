using System;using System.IO;using System.Linq;using System.Xml;using CodeWalker.GameFiles;
var dir=args[0];var o=args[1];
foreach(var f in Directory.GetFiles(dir,"*.ydr.xml")){var n=Path.GetFileName(f).Replace(".ydr.xml","");JenkIndex.Ensure(n);
 var d=new XmlDocument();d.Load(f);var bytes=XmlMeta.GetYdrData(d,dir);File.WriteAllBytes(Path.Combine(o,n+".ydr"),bytes);}
{var d=new XmlDocument();d.Load(Path.Combine(dir,"rp_signs.ytyp.xml"));File.WriteAllBytes(Path.Combine(o,"rp_signs.ytyp"),XmlMeta.GetData(d,MetaFormat.RSC,dir));}
// zurücklesen
foreach(var f in Directory.GetFiles(o,"rp_sign_*.ydr")){var b=File.ReadAllBytes(f);var y=new YdrFile();y.Load(b);var g=y.Drawable;
 Console.WriteLine($"{Path.GetFileName(f)} {b.Length} magic {BitConverter.ToUInt32(b,0):X} v{BitConverter.ToUInt32(b,4)} name {g.Name} bb {g.BoundingBoxMin} {g.BoundingBoxMax} r {g.BoundingSphereRadius}");
 foreach(var t in g.ShaderGroup.TextureDictionary.Textures.data_items)Console.WriteLine($"  tex {t.Name} {t.Width}x{t.Height} mips {t.Levels} {t.Format} stride {t.Stride} bytes {t.Data.FullData.Length}");
 foreach(var s in g.ShaderGroup.Shaders.data_items)Console.WriteLine($"  shader {s.Name.Hash:X} file {s.FileName.Hash:X} (soll {JenkHash.GenHash("default"):X} {JenkHash.GenHash("default.sps"):X}) params {s.ParameterCount} bucket {s.RenderBucketMask:X} "+string.Join(" ",s.ParametersList.Parameters.Select(p=>p.Data is TextureBase tb?"tex:"+tb.Name:p.Data?.ToString())));
 foreach(var m in g.AllModels)foreach(var q in m.Geometries)Console.WriteLine($"  geom verts {q.VerticesCount} idx {q.IndicesCount} stride {q.VertexStride} flags {q.VertexData.Info.Flags:X} types {q.VertexData.Info.Types} mask {m.RenderMaskFlags:X}");
 if(g.Bound is BoundComposite c){Console.WriteLine($"  comp {c.BoxMin} {c.BoxMax}");foreach(var k in c.Children.data_items)Console.WriteLine($"    {k.Type} {k.BoxMin} {k.BoxMax} centre {k.SphereCenter} mat {k.MaterialIndex} pos {k.Transform.M41} {k.Transform.M42} {k.Transform.M43} tr {k.Transform.TranslationVector} flags {k.CompositeFlags1.Flags1} | {k.CompositeFlags1.Flags2}");}else Console.WriteLine("  KEINE KOLLISION");
}
{var b=File.ReadAllBytes(Path.Combine(o,"rp_signs.ytyp"));var y=new YtypFile();var en=RpfFile.CreateResourceFileEntry(ref b,0);b=ResourceBuilder.Decompress(b);y.Load(b,en);Console.WriteLine($"ytyp {b.Length} {y.CMapTypes.name.Hash:X} n={y.AllArchetypes?.Length}");foreach(var a in y.AllArchetypes)Console.WriteLine($"  {a._BaseArchetypeDef.name.Hash:X} soll {JenkHash.GenHash(a==null?"":"x"):X} phys {a._BaseArchetypeDef.physicsDictionary.Hash:X} asset {a._BaseArchetypeDef.assetType} {a._BaseArchetypeDef.assetName.Hash:X} lod {a._BaseArchetypeDef.lodDist} flags {a._BaseArchetypeDef.flags} {a._BaseArchetypeDef.bbMin} {a._BaseArchetypeDef.bbMax}");
foreach(var n in new[]{"rp_sign_post","rp_sign_beam","rp_sign_board"})Console.WriteLine($"  {n} {JenkHash.GenHash(n):X}");}
