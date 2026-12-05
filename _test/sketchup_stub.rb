# encoding: UTF-8
# Stub API SketchUp secukupnya untuk menguji Chiisa Flange secara headless.
# Bukan emulator SketchUp: cukup untuk menjalankan main.rb + builder.rb dan
# memeriksa volume, jumlah lubang, atribut, dan nama grup.

$loaded = {}

def file_loaded?(f)
  $loaded[f] ? true : false
end

def file_loaded(f)
  $loaded[f] = true
end

module Geom
  class Point3d
    attr_accessor :x, :y, :z
    def initialize(x = 0.0, y = 0.0, z = 0.0)
      @x = x.to_f
      @y = y.to_f
      @z = z.to_f
    end
  end

  class Vector3d
    attr_accessor :x, :y, :z
    def initialize(x = 0.0, y = 0.0, z = 0.0)
      @x = x.to_f
      @y = y.to_f
      @z = z.to_f
    end

    def length
      Math.sqrt(@x * @x + @y * @y + @z * @z)
    end
  end

  class Transformation
    def self.new(*_a)
      Object.new
    end
  end

  class PolygonMesh
    attr_reader :points, :polygons
    def initialize(_n = 0, _m = 0)
      @points = []
      @polygons = []
    end

    def add_point(pt)
      @points << [pt.x, pt.y, pt.z]
      @points.length - 1
    end

    def add_polygon(*ids)
      @polygons << ids
    end
  end
end

module Sketchup
  MESSAGES = []

  class << self
    attr_accessor :active_model, :status_text
  end

  class Vertex
    attr_reader :position
    def initialize(pt)
      @position = pt
    end
  end

  class Edge
    attr_accessor :smooth, :soft
    attr_reader :start, :end
    def initialize(a, b)
      @start = Vertex.new(a)
      @end = Vertex.new(b)
      @smooth = false
      @soft = false
    end

    def key
      ka = [@start.position.x, @start.position.y, @start.position.z].map { |v| v.round(6) }
      kb = [@end.position.x, @end.position.y, @end.position.z].map { |v| v.round(6) }
      (ka <=> kb) <= 0 ? [ka, kb] : [kb, ka]
    end
  end

  class Face
    attr_reader :points, :thickness
    attr_accessor :parent
    def initialize(pts)
      @points = pts
      @thickness = 0.0
      @parent = nil
    end

    def pushpull(h)
      @thickness = h.to_f
      self
    end

    def normal
      Geom::Vector3d.new(0.0, 0.0, @normal_dir || 1.0)
    end

    # Membalik arah bidang (SketchUp: Face#reverse!).
    def reverse!
      @normal_dir = -(@normal_dir || 1.0)
      self
    end

    def bounds
      xs = @points.map { |p| p.x }
      ys = @points.map { |p| p.y }
      zs = @points.map { |p| p.z }
      Bounds.new(xs.min, xs.max, ys.min, ys.max, zs.min, zs.max)
    end

    # Meniru SketchUp: membuang cakram = menambah "lubang" pada bidang induk.
    def erase!
      if @parent.respond_to?(:punched_area)
        @parent.punched_area += area
        @parent.items.delete(self)
      end
      true
    end

    def area
      return 0.0 if @points.length < 3
      a = 0.0
      n = @points.length
      n.times do |i|
        p0 = @points[i]
        p1 = @points[(i + 1) % n]
        a += p0.x * p1.y - p1.x * p0.y
      end
      (a / 2.0).abs
    end

    def volume
      base = area
      base -= @parent.punched_area if @parent.respond_to?(:punched_area)
      base = 0.0 if base < 0.0
      base * @thickness.abs
    end
  end

  class Entities
    attr_reader :items
    def initialize
      @items = []
      @mesh_polys = []
      @cut = 0.0
      @punched_area = 0.0
    end

    def to_a
      @items.dup
    end

    def add_group
      g = Group.new(self)
      @items << g
      g
    end

    def add_face(pts)
      f = Face.new(pts)
      f.parent = self
      f.instance_variable_set(:@normal_dir,
                              defined?($SU_DOWN_NORMAL) && $SU_DOWN_NORMAL ? -1.0 : 1.0)
      @items << f
      f
    end

    attr_accessor :punched_area

    # Meniru Entities#add_circle: membentuk satu bidang cakram di bidang datar.
    def add_circle(center, _normal, radius, segments)
      pts = []
      segments.times do |i|
        t = 2.0 * Math::PI * i / segments
        pts << Geom::Point3d.new(center.x + radius * Math.cos(t),
                                 center.y + radius * Math.sin(t),
                                 center.z)
      end
      add_face(pts)
      []
    end

    def add_edges(pts)
      pts.each_cons(2) { |a, b| @items << Edge.new(a, b) }
    end

    def add_faces_from_mesh(pm, _flags = 0)
      @mesh_polys.concat(pm.polygons)
      @mesh_points = pm.points
      # buat edge unik dari poligon
      seen = {}
      pm.polygons.each do |q|
        q.length.times do |i|
          a = pm.points[q[i]]
          b = pm.points[q[(i + 1) % q.length]]
          e = Edge.new(Geom::Point3d.new(*a), Geom::Point3d.new(*b))
          next if seen[e.key]
          seen[e.key] = true
          @items << e
        end
      end
      @items
    end

    def grep(klass)
      @items.select { |i| i.is_a?(klass) }
    end

    def erase_entities(*ents)
      ents.each do |e|
        e.erase! if e.respond_to?(:erase!)
        @items.delete(e)
      end
      true
    end

    def mesh_volume
      return nil if @mesh_polys.nil? || @mesh_polys.empty?
      v = 0.0
      @mesh_polys.each do |q|
        p0 = @mesh_points[q[0]]
        p1 = @mesh_points[q[1]]
        p2 = @mesh_points[q[2]]
        p3 = @mesh_points[q[3]]
        v += tet(p0, p1, p2) + tet(p0, p2, p3)
      end
      v
    end

    def mesh_points
      @mesh_points || []
    end

    def add_cut(vol)
      @cut += vol
    end

    def cut
      @cut
    end

    def faces
      @items.select { |i| i.is_a?(Face) }
    end

    private

    def tet(a, b, c)
      (a[0] * (b[1] * c[2] - b[2] * c[1]) -
       a[1] * (b[0] * c[2] - b[2] * c[0]) +
       a[2] * (b[0] * c[1] - b[1] * c[0])) / 6.0
    end
  end

  class Group
    attr_accessor :parent

    # Meniru SketchUp: memakai grup yang sudah dihapus -> error.
    def alive!
      return true if @valid
      raise 'reference to deleted Group'
    end

    def name
      alive!
      @name
    end

    def name=(v)
      alive!
      @name = v
    end

    def entities
      alive!
      @entities
    end
    attr_reader :attributes, :cut_volume, :subtract_calls
    def initialize(parent = nil)
      @parent = parent
      @entities = Entities.new
      @attributes = {}
      @cut_volume = 0.0
      @subtract_calls = 0
      @name = ''
      @valid = true
      $eid = 0 unless defined?($eid)
      $eid += 1
      @eid = $eid
    end

    def entityID
      @eid
    end

    # bisa dipaksa false oleh uji untuk meniru bodi tidak solid
    attr_accessor :solid_flag

    def manifold?
      return false if defined?($force_not_solid) && $force_not_solid
      @solid_flag.nil? ? true : @solid_flag
    end

    def set_attribute(dict, key, value)
      @attributes[dict] ||= {}
      @attributes[dict][key] = value
    end

    def get_attribute(dict, key, default = nil)
      @attributes[dict] ||= {}
      @attributes[dict].key?(key) ? @attributes[dict][key] : default
    end

    def valid?
      @valid
    end

    def erase!
      @valid = false
      begin
        @parent.items.delete(self) if @parent.respond_to?(:items)
      rescue StandardError
        nil
      end
      true
    end

    def volume
      alive!
      base = @entities.mesh_volume
      if base.nil?
        base = @entities.faces.map { |f| f.volume }.inject(0.0) { |s, x| s + x }
        base = -base if base < 0.0
        base - @cut_volume
      else
        base - @cut_volume
      end
    end

    def bounds
      alive!
      pts = bounds_points
      pts = [[0, 0, 0]] if pts.empty?
      xs = pts.map { |p| p[0] }
      ys = pts.map { |p| p[1] }
      zs = pts.map { |p| p[2] }
      Bounds.new(xs.min, xs.max, ys.min, ys.max, zs.min, zs.max)
    end

    def bounds_points
      pts = @entities.mesh_points.map { |p| p.dup }
      @entities.faces.each do |f|
        f.points.each do |p|
          pts << [p.x, p.y, p.z]
          pts << [p.x, p.y, p.z + f.thickness]
        end
      end
      pts
    end

    # Boolean tiruan yang MENIRU SketchUp: hasilnya entitas grup BARU,
    # grup asli dan grup pemotong dibuang (referensi lama jadi mati).
    # Set $SU_REPLACE = false untuk meniru perilaku "diubah di tempat".
    def subtract(other)
      alive!
      @subtract_calls += 1
      $subtract_total = (defined?($subtract_total) ? $subtract_total : 0) + 1

      # Mode "boolean bohong": SketchUp membalas sukses tapi tidak memotong
      # apa pun (kasus nyata: flange jadi tanpa lubang baut, tanpa error).
      # Mode "SketchUp user 2020": subtract membuang bodi dan yang tersisa
      # justru bentuk silinder pemotong (bukan hasil potong).
      if defined?($SU_BROKEN) && $SU_BROKEN
        newg = @parent.add_group
        newg.adopt(other.entities)
        newg.set_cut(0.0)
        kill
        (other.kill rescue nil)
        return newg
      end

      if defined?($SU_NOCUT) && $SU_NOCUT
        (other.kill rescue nil)
        return true
      end
      vol = other.volume
      hb = other.bounds.height
      tb = bounds.height
      vol = vol * (tb / hb) if hb > 0.0 && tb > 0.0 && hb > tb

      parent = @parent
      tool_parent = other.parent

      if !defined?($SU_REPLACE) || $SU_REPLACE
        newg = parent.add_group
        newg.adopt(@entities)
        newg.set_cut(@cut_volume + vol)
        kill
      else
        set_cut(@cut_volume + vol)
        newg = self
      end

      other.kill
      (tool_parent.items.delete(other) rescue nil)
      newg
    end

    def kill
      @valid = false
      begin
        @parent.items.delete(self) if @parent.respond_to?(:items)
      rescue StandardError
        nil
      end
      true
    end

    def adopt(entities)
      @entities = entities
    end

    def set_cut(v)
      @cut_volume = v
    end
  end

  class Bounds
    attr_reader :xmin, :xmax, :ymin, :ymax, :zmin, :zmax
    def initialize(xmin, xmax, ymin, ymax, zmin, zmax)
      @xmin = xmin; @xmax = xmax
      @ymin = ymin; @ymax = ymax
      @zmin = zmin; @zmax = zmax
    end

    def width
      @xmax - @xmin
    end

    def height
      @zmax - @zmin
    end

    def depth
      @ymax - @ymin
    end

    def center
      Geom::Point3d.new((@xmin + @xmax) / 2.0, (@ymin + @ymax) / 2.0,
                        (@zmin + @zmax) / 2.0)
    end
  end

  class Selection
    attr_reader :items
    def initialize
      @items = []
    end

    def clear
      @items = []
    end

    def add(e)
      @items << e
    end
  end

  class Model
    attr_reader :active_entities, :selection, :operations, :definitions
    attr_accessor :attributes
    def initialize
      @active_entities = Entities.new
      @selection = Selection.new
      @operations = []
      @attributes = {}
      @definitions = Definitions.new
    end

    def start_operation(name, _disable = false)
      @operations << [:start, name]
      (@snapshots ||= []) << (@active_entities.items.dup)
      true
    end

    def commit_operation
      @operations << [:commit]
      (@snapshots ||= []).pop
      true
    end

    # Meniru SketchUp: semua yang dibuat di dalam operasi dibuang lagi.
    def abort_operation
      @operations << [:abort]
      snap = (@snapshots ||= []).pop
      @active_entities.items.replace(snap) if snap
      true
    end

    def set_attribute(dict, key, value)
      @attributes[dict] ||= {}
      @attributes[dict][key] = value
    end

    def get_attribute(dict, key, default = nil)
      @attributes[dict] ||= {}
      @attributes[dict].key?(key) ? @attributes[dict][key] : default
    end
  end

  class Definitions
    def add(_name)
      Object.new
    end
  end

  class Extension
  end

  def self.register_extension(ext, load_it = false)
    if load_it
      path = ext.instance_variable_get(:@path)
      load(path) if path && File.exist?(path)
    end
    true
  end
end

class SketchupExtension
  attr_accessor :description, :version, :creator, :copyright
  def initialize(name, path)
    @name = name
    @path = path
  end

  def name
    @name
  end
end

module UI
  def self.messagebox(text, *_a)
    Sketchup::MESSAGES << text.to_s
    nil
  end

  def self.menu(_name)
    Menu.new
  end

  class Menu
    def add_submenu(_name)
      Menu.new
    end

    def add_item(_cmd)
      true
    end

    def add_separator
      true
    end
  end

  class Command
    attr_accessor :tooltip, :status_bar_text, :menu_text, :small_icon, :large_icon
    def initialize(_text = '', &blk)
      @blk = blk
    end

    def call
      @blk.call if @blk
    end
  end

  class Toolbar
    attr_reader :name, :items

    @@instances = []

    def self.instances
      @@instances
    end

    def initialize(name)
      @name = name
      @items = []
      @@instances << self
    end

    def add_item(c)
      @items << c
    end

    def restore
      true
    end

    def show
      true
    end
  end

  class HtmlDialog
    attr_reader :html, :scripts, :callbacks
    def initialize(_spec)
      @callbacks = {}
      @scripts = []
      @visible = false
      @html = ''
    end

    def set_html(h)
      @html = h
    end

    def add_action_callback(name, &blk)
      @callbacks[name] = blk
    end

    def center
      true
    end

    def show
      @visible = true
    end

    def visible?
      @visible
    end

    def bring_to_front
      true
    end

    def execute_script(js)
      @scripts << js
      true
    end

    # panggil callback seperti sketchup.nama(...) dari halaman
    def fire(name, payload = '')
      cb = @callbacks[name]
      raise "callback #{name} tidak ada" if cb.nil?
      cb.call(self, payload)
    end
  end
end
