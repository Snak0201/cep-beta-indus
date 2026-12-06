require "csv"

namespace :import do
  desc "db/data の CSV から曲・ユニット・キャラクターを投入する（何度実行しても重複しない）"
  task :songs_and_characters, [ :data_dir ] => :environment do |_task, args|
    data_dir = Pathname.new(args[:data_dir] || Rails.root.join("db/data"))
    # 誕生日は「4/2」のように年がないため、投入時に使う仮の年（うるう年の2/29にも対応できる年）
    birthday_year = 2000
    # 「ユニット1」などは名前のないユニットを区別するための番号、ソロはキャラクター名の歌唱なので、いずれも Performer の name は空にする
    nameless_unit_label = /\Aユニット\d+\z/

    read_csv = ->(file) { CSV.read(data_dir.join(file), headers: true, encoding: "bom|utf-8") }
    # name を持たない Performer（番号ユニット・ソロ）は、所属キャラクターの組み合わせで既存の行を探す
    find_or_create_nameless = ->(characters, solo:) {
      member_ids = characters.map(&:id).sort
      Performer.where(name: nil, solo: solo).find { |p| p.character_ids.sort == member_ids } ||
        Performer.create!(name: nil, solo: solo)
    }

    character_rows = read_csv.call("characters.csv")
    unit_rows = read_csv.call("units.csv")
    song_rows = read_csv.call("songs.csv")

    ActiveRecord::Base.transaction do
      character_rows.each do |row|
        birthday = row["誕生日"].presence&.then do |md|
          month, day = md.split("/").map(&:to_i)
          Date.new(birthday_year, month, day)
        end

        Character.find_or_create_by!(name: row["名前"]) do |c|
          c.color = row["色"]
          c.birthday = birthday
        end
      end

      unit_members = Hash.new { |h, k| h[k] = [] }
      unit_rows.each { |row| unit_members[row["ユニット名"]] << row["キャラクター名"] }

      unit_performers = unit_members.to_h do |label, member_names|
        characters = member_names.map { |name| Character.find_by!(name: name) }

        performer =
          if label.match?(nameless_unit_label)
            find_or_create_nameless.call(characters, solo: false)
          else
            Performer.find_or_create_by!(name: label) do |p|
              p.solo = false
            end
          end

        characters.each do |character|
          PerformerMember.find_or_create_by!(performer: performer, character: character)
        end

        [ label, performer ]
      end

      song_rows.each do |row|
        category = Category.find_or_create_by!(name: row["カテゴリ"])
        performer_name = row["歌唱"]

        performer =
          if (character = Character.find_by(name: performer_name))
            solo_performer = find_or_create_nameless.call([ character ], solo: true)
            PerformerMember.find_or_create_by!(performer: solo_performer, character: character)
            solo_performer
          else
            unit_performers.fetch(performer_name) { raise "歌唱「#{performer_name}」がユニット一覧にもキャラクターにもありません" }
          end

        if (row["ソロ"] == "1") != performer.solo
          warn "警告: 「#{row['名前']}」の歌唱「#{performer_name}」は ソロ=#{row['ソロ']} の指定ですが、" \
               "歌唱者は solo=#{performer.solo} として扱います"
        end

        Song.find_or_create_by!(title: row["名前"], performer: performer, category: category)
      end
    end

    puts "投入完了: 曲 #{Song.count} 件 / ユニット・ソロ #{Performer.count} 件 / キャラクター #{Character.count} 件"
  end
end
