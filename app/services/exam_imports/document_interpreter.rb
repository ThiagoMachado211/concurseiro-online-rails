require 'rexml/document'
require 'rexml/xpath'
module ExamImports
  class DocumentInterpreter
    class Error < StandardError; end
    def self.answer_key(pages, modality:)
      allowed = {true_false: %w[C E], multiple_choice: %w[A B C D E]}.fetch(modality)
      answers = {}
      pages.each do |page|
        pending = nil
        page.fetch(:layout_text).each_line do |line|
          if (m = line.strip.match(/\A(?:Item|Quest(?:ão|ões))\s+(.+)\z/i))
            raise Error, 'Unpaired item row' if pending
            pending = m[1].split
            raise Error, 'Invalid item row' unless pending.all? { |n| n.match?(/\A\d+\z/) }
          elsif (m = line.strip.match(/\A(?:Gabarito|Respostas?)\s+(.+)\z/i))
            tokens = m[1].upcase.split
            raise Error, 'Unpaired or unequal answer row' unless pending && pending.size == tokens.size
            pending.zip(tokens).each do |n, token|
              number = n.to_i
              next if number.zero? && token == '0'
              raise Error, "Invalid answer #{n}: #{token}" unless number.positive? && (allowed.include?(token) || token == 'X')
              raise Error, "Duplicate item #{number}" if answers.key?(number)
              answers[number] = {number: number, answer: token == 'X' ? nil : token, raw_answer: token, annulled: token == 'X', source_page: page.fetch(:number)}
            end
            pending = nil
          end
        end
        raise Error, 'Unpaired item row at page end' if pending
      end
      raise Error, 'No supported answer rows' if answers.empty?
      answers
    end

    def self.coordinate_pages(xml)
      raise Error, 'Unexpected XML entity declaration' if xml.match?(/<!ENTITY/i)
      doc = REXML::Document.new(xml.gsub(/<!DOCTYPE[^>]*>/i, ''))
      REXML::XPath.match(doc, '//*[local-name()="page"]').map.with_index(1) do |page, index|
        lines = REXML::XPath.match(page, './/*[local-name()="line"]').map do |line|
          words = REXML::XPath.match(line, './*[local-name()="word"]').map do |word|
            {text: word.text.to_s, x: Float(word.attributes['xMin']), y: Float(word.attributes['yMin']), right: Float(word.attributes['xMax'])}
          end
          {x: Float(line.attributes['xMin']), y: Float(line.attributes['yMin']), right: Float(line.attributes['xMax']), words: words, text: words.map { |w| w[:text] }.join(' ')}
        end
        {number: index, width: Float(page.attributes['width']), height: Float(page.attributes['height']), lines: lines}
      end
    rescue REXML::ParseException, ArgumentError => e
      raise Error, "Invalid coordinate XML: #{e.message}"
    end

    def self.reading_lines(page, columns:)
      raise Error, 'Unsupported column count' unless [1, 2].include?(columns)
      lines = page[:lines].reject { |l| l[:text].match?(/\ACEBRASPE\s*[–-].*Edital:/i) || l[:text].match?(/\AEspaço livre\z/i) }
      # Keep full-width lines before column content when they are introductory.
      groups = if columns == 2
        mid = page[:width] / 2
        wide, narrow = lines.partition { |l| l[:x] < mid - 10 && l[:right] > mid + 10 }
        [wide, narrow.select { |l| l[:x] < mid }, narrow.select { |l| l[:x] >= mid }]
      else
        [lines]
      end
      groups.flat_map do |group|
        rows = []
        group.sort_by { |l| [l[:y], l[:x]] }.each do |line|
          if rows.last && (rows.last[:y] - line[:y]).abs <= 2.0
            rows.last[:words].concat(line[:words])
          else
            rows << {y: line[:y], words: line[:words].dup}
          end
        end
        rows.map do |row|
          words = row[:words].sort_by { |w| w[:x] }
          {page: page[:number], x: words.first[:x], y: row[:y], text: words.map { |w| w[:text] }.join(' ')}
        end
      end
    end

    def self.questions(pages, answers:, modality:, columns:)
      expected = answers.keys.sort
      result = []
      context = []
      active_context = ""
      current = nil
      pages.each do |page|
        rows = reading_lines(page, columns: columns)
        rows.each do |row|
          text = row[:text].strip
          next if text.empty?
          match = text.match(/\A(?:QUESTÃO\s+|ITEM\s+)?(\d{1,3})(?:\s*[-–.:]\s*|\s+|\z)(.*)\z/i)
          if match && match[1].to_i == expected[result.size] && (row[:x] < 40 || (columns == 2 && (row[:x] - page[:width]/2).abs < 22) || text.match?(/\A(?:QUESTÃO|ITEM)/i))
            active_context = context.join("\n") unless context.empty?
            current = {margin: row[:x], last_y: row[:y], number: match[1].to_i, source_page: row[:page], lines: [], context_candidate: active_context, review_required: true}
            current[:lines] << match[2] unless match[2].empty?
            result << current
            context = []
          elsif current && modality == :multiple_choice && text.match?(/\A(?:\([A-E]\)|[A-E][).])\s+/)
            current[:lines] << text
            current[:last_y] = row[:y]
          elsif current && row[:page] == current[:source_page] && row[:x] >= current[:margin] + 10 && row[:x] < current[:margin] + 120 && context.empty? && (row[:y] - current[:last_y] <= 17 || ((row[:x] - current[:margin] - 18).abs <= 2 && row[:y] - current[:last_y] <= 26)) && row[:y] >= current[:last_y]
            current[:lines] << text
            current[:last_y] = row[:y]
          else
            context << text
          end
        end
      end
      raise Error, "Missing items: #{(expected - result.map { |q| q[:number] }).join(', ')}" unless result.map { |q| q[:number] } == expected
      result.map do |q|
        q.delete(:margin)
        q.delete(:last_y)
        lines = q.delete(:lines)
        alternatives = []
        statement = []
        lines.each do |line|
          if modality == :multiple_choice && (m = line.match(/\A(?:\(([A-E])\)|([A-E])[).])\s*(.+)\z/))
            alternatives << {letter: m[1] || m[2], text: m[3]}
          elsif alternatives.any?
            alternatives.last[:text] += ' ' + line
          else
            statement << line
          end
        end
        raise Error, "Empty statement #{q[:number]}" if statement.join.strip.empty?
        if modality == :multiple_choice
          letters = alternatives.map { |a| a[:letter] }
          raise Error, "Invalid alternatives #{q[:number]}" unless letters.size >= 2 && letters.uniq == letters && (answers.fetch(q[:number])[:annulled] || letters.include?(answers.fetch(q[:number])[:answer]))
        end
        q.merge(statement: statement.join(' '), alternatives: alternatives, answer: answers.fetch(q[:number])[:answer], annulled: answers.fetch(q[:number])[:annulled], answer_source_page: answers.fetch(q[:number])[:source_page])
      end
    end

    def self.notice(pages)
      text = pages.map { |p| p.fetch(:layout_text) }.join("\n")
      section = text.match(/^\s*\d+(?:\.\d+)*\s+(?:DOS\s+)?(?:OBJETOS DE AVALIAÇÃO|CONTEÚDO PROGRAMÁTICO).*$/i)
      {heading: section&.[](0)&.strip, syllabus_candidate: section ? text[section.begin(0)..] : nil, review_required: true}
    end

    def self.call(notice:, exam:, answer_key:, modality:, columns:)
      answers = self.answer_key(answer_key.fetch(:pages), modality: modality)
      pages = coordinate_pages(exam.fetch(:coordinates_xml))
      raise Error, 'Coordinate page count mismatch' unless pages.size == exam.fetch(:page_count)
      items = questions(pages, answers: answers, modality: modality, columns: columns)
      {notice: self.notice(notice.fetch(:pages)), modality: modality, questions: items, images: exam.fetch(:images), warnings: ['Context boundaries and graphics association require review'], ready_for_persistence: false}
    end
  end
end