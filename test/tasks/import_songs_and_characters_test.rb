require "test_helper"
require "rake"
require "tmpdir"

class ImportSongsAndCharactersTest < ActiveSupport::TestCase
  TASK_NAME = "import:songs_and_characters".freeze

  CHARACTERS = <<~CSV
    名前,色,誕生日
    花海咲季,#e30f25,4/2
    月村手毬,#0c7bbb,
    藤田ことね,#f6a10c,8/11
  CSV

  UNITS = <<~CSV
    ユニット名,キャラクター名
    初星学園,花海咲季
    初星学園,月村手毬
    ユニット1,花海咲季
    ユニット1,月村手毬
    ユニット1,藤田ことね
    ユニット2,月村手毬
    ユニット2,藤田ことね
  CSV

  SONGS = <<~CSV
    名前,歌唱,ソロ,カテゴリ
    初,初星学園,0,全体曲
    がむしゃらに行こう！,ユニット1,0,イベント曲
    Ready?,ユニット2,0,ユニット曲
    Fighting My Way,花海咲季,1,ソロ曲
  CSV

  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?(TASK_NAME)
    PerformerMember.delete_all
    Song.delete_all
    Performer.delete_all
    Category.delete_all
    Character.delete_all
  end

  test "CSV の内容どおりに件数が登録される" do
    out, err = with_csv_dir { |dir| run_import(dir) }

    assert_equal 4, Song.count
    assert_equal 3, Character.count
    assert_equal 4, Performer.count
    assert_equal 3, Performer.where(name: nil).count
    assert_equal 8, PerformerMember.count
    assert_equal 4, Category.count
    assert_match "投入完了: 曲 4 件", out
    assert_empty err
  end

  test "同じデータを2回投入しても件数は変わらない" do
    with_csv_dir do |dir|
      run_import(dir)
      first = counts

      run_import(dir)

      assert_equal first, counts
    end
  end

  test "キャラクターの色と誕生日が登録される" do
    with_csv_dir do |dir|
      run_import(dir)

      character = Character.find_by!(name: "花海咲季")

      assert_equal "#e30f25", character.color
      assert_equal Date.new(2000, 4, 2), character.birthday
    end
  end

  test "誕生日が空欄のキャラクターは birthday が nil になる" do
    with_csv_dir do |dir|
      run_import(dir)

      assert_nil Character.find_by!(name: "月村手毬").birthday
    end
  end

  test "BOM 付きの characters.csv でも先頭列を正しく読む" do
    with_csv_dir(bom: true) do |dir|
      run_import(dir)

      assert_equal %w[月村手毬 花海咲季 藤田ことね], Character.pluck(:name).sort
    end
  end

  test "名前付きユニットは name が入り solo=false で、所属キャラクターを持つ" do
    with_csv_dir do |dir|
      run_import(dir)

      unit = Performer.find_by!(name: "初星学園")

      refute unit.solo
      assert_equal %w[月村手毬 花海咲季], unit.characters.pluck(:name).sort
    end
  end

  test "番号だけのユニットは name が空で、所属キャラクターを持つ" do
    with_csv_dir do |dir|
      run_import(dir)

      song = Song.find_by!(title: "がむしゃらに行こう！")

      assert_nil song.performer.name
      refute song.performer.solo
      assert_equal %w[月村手毬 花海咲季 藤田ことね], song.performer.characters.pluck(:name).sort
    end
  end

  test "キャラクター名の歌唱はソロ扱いで、name は空のまま、そのキャラクターだけを所属に持つ" do
    with_csv_dir do |dir|
      run_import(dir)

      performer = Song.find_by!(title: "Fighting My Way").performer

      assert_nil performer.name
      assert performer.solo
      assert_equal %w[花海咲季], performer.characters.pluck(:name)
    end
  end

  test "曲がカテゴリと歌唱者に紐付く" do
    with_csv_dir do |dir|
      run_import(dir)

      song = Song.find_by!(title: "Fighting My Way")

      assert_nil song.performer.name
      assert_equal %w[花海咲季], song.performer.characters.pluck(:name)
      assert_equal "ソロ曲", song.category.name
    end
  end

  test "CSV のソロ列と歌唱者の種別が一致していれば警告を出さない" do
    with_csv_dir do |dir|
      _out, err = run_import(dir)

      assert_empty err
    end
  end

  test "ソロ列と歌唱者の種別が食い違う場合は警告を出し、歌唱者の種別を優先する" do
    songs = <<~CSV
      名前,歌唱,ソロ,カテゴリ
      がむしゃらに行こう！,ユニット1,1,イベント曲
    CSV

    with_csv_dir(songs: songs) do |dir|
      _out, err = run_import(dir)

      assert_match "ソロ=1", err
      refute Song.find_by!(title: "がむしゃらに行こう！").performer.solo
    end
  end

  test "未知の歌唱者があると例外になり、途中まで投入したデータは残らない" do
    songs = <<~CSV
      名前,歌唱,ソロ,カテゴリ
      未知の曲,存在しない歌唱者,0,全体曲
    CSV

    with_csv_dir(songs: songs) do |dir|
      error = assert_raises(RuntimeError) { run_import(dir) }

      assert_match "存在しない歌唱者", error.message
      assert_equal 0, Character.count
      assert_equal 0, Performer.count
      assert_equal 0, Song.count
    end
  end

  private

  def run_import(data_dir)
    task = Rake::Task[TASK_NAME]
    task.reenable
    capture_io { task.invoke(data_dir.to_s) }
  end

  def counts
    {
      songs: Song.count,
      characters: Character.count,
      performers: Performer.count,
      performer_members: PerformerMember.count,
      categories: Category.count
    }
  end

  def with_csv_dir(characters: CHARACTERS, units: UNITS, songs: SONGS, bom: false)
    Dir.mktmpdir do |dir|
      dir = Pathname.new(dir)
      characters_csv = bom ? "\uFEFF#{characters}" : characters
      File.write(dir.join("characters.csv"), characters_csv, encoding: "UTF-8")
      File.write(dir.join("units.csv"), units, encoding: "UTF-8")
      File.write(dir.join("songs.csv"), songs, encoding: "UTF-8")
      yield dir
    end
  end
end
