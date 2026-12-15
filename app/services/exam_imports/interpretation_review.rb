require 'digest'
module ExamImports
  class InterpretationReview
    def self.normalize(text)
      text.to_s.gsub(/\s+/, '')
    end

    def self.contexts(items, source_file:)
      contexts = []
      previous = nil
      questions = items.map do |item|
        candidate = item.fetch(:context_candidate, '').strip
        candidate = candidate.sub(/\ACada um dos itens da prova objetiva.*?^BLOCO [IVX]+\s*$/m, '').strip
        candidate = candidate.sub(/\ABLOCO [IVX]+\s*\n/, '').strip
        if candidate.empty?
          previous = nil
        elsif previous.nil? || normalize(previous[:text]) != normalize(candidate)
          previous = {id: "#{source_file}:context:#{item.fetch(:number)}", text: candidate, source_file: source_file, first_question: item.fetch(:number), source_page_candidate: item.fetch(:source_page), question_numbers: [], review_required: true}
          contexts << previous
        end
        previous[:question_numbers] << item.fetch(:number) if previous
        item.merge(context_id: previous&.fetch(:id), source_file: source_file, review_required: true)
      end
      {contexts: contexts, questions: questions}
    end

    def self.syllabus(pages)
      text = pages.map { |p| p.fetch(:layout_text).lines.reject { |l| l.strip.match?(/\A\d+\z/) }.join }.join("\n")
      section = text.match(/^\s*\d+(?:\.\d+)*\s+CONHECIMENTOS\s*$/i)
      return {subjects: [], warnings: ['Knowledge section not recognized'], review_required: true} unless section
      body = text[section.end(0)..].split(/^\s*(?:ANEXO\s+[IVXLCDM]+)\s*$/i, 2).first.to_s
      body = body.gsub(/LÍNGUA ESTRANGEIRA \(INGLÊS OU ESPANHOL\): I LÍNGUA INGLESA:/, "LÍNGUA INGLESA:").gsub(/II LÍNGUA\s+ESPANHOLA:/, "\nLÍNGUA ESPANHOLA:")
      # Remove a terminal administrative signature, not syllabus headings.
      body = body.sub(
        /^[ \t]*[\p{Lu}]+(?:[ \t]+[\p{Lu}]+){1,8}[ \t]*\r?\n[ \t]*(?:DIRETOR(?:A)?(?:-GERAL)?|PRESIDENTE|REITOR(?:A)?|SECRET[ÁA]RIO|SECRET[ÁA]RIA)\b[\p{Lu}\s\-–.,]*\z/,
        ''
      )
      subjects = []
      current = nil
      block = nil
      body.each_line do |line|
        line = line.strip
        if (m = line.match(/\ABLOCO\s+([IVX]+)\z/))
          block = m[1]
          current = nil
        elsif (m = line.match(/\A([\p{Lu}][\p{Lu}\s()\/–-]+):\s*(.*)\z/))
          current = {name: m[1], block: block, raw: m[2].dup}
          subjects << current
        elsif current
          current[:raw] << ' ' << line
        end
      end
      subjects.each do |subject|
        raw = subject[:raw]
        markers = raw.to_enum(:scan, /(?:\A|(?<=\. )|(?<=\s))([1-9]\d*(?:\.\d+)*)(?:\.)?\s+(?=\p{Lu})/).map { Regexp.last_match.dup }
        subject[:topics] = markers.each_with_index.map do |m, i|
          code = m[1]
          {code: code, parent_code: code.include?('.') ? code.split('.')[0...-1].join('.') : nil, name: raw[m.end(0)...(markers[i+1]&.begin(0) || raw.length)].strip.sub(/\.\z/, ''), review_required: true}
        end
      end
      {subjects: subjects, warnings: ['Candidate taxonomy: verify boundaries, legal citations and language subdivisions'], review_required: true}
    end

    def self.page_assets(items, inventory, assets)
      assets.map do |asset|
        page = asset.fetch(:page)
        asset.merge(question_numbers: items.select { |q| q[:source_page] == page }.map { |q| q[:number] }, raster_inventory: inventory.select { |i| i[:page] == page }, association: 'page_only', review_required: true)
      end
    end
  end
end