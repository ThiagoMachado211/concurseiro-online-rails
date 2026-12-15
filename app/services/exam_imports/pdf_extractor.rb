module ExamImports
  class PdfExtractor
    class Error < StandardError; end

    MIN_TEXT_CHARACTERS = 20

    def initialize(path, runner: CommandRunner)
      @path = File.expand_path(path)
      @runner = runner
    end

    def call
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      metadata = PdfValidator.new(@path, runner: @runner).call

      text = @runner.call(
        "pdftotext", "-enc", "UTF-8", @path, "-"
      )

      layout = @runner.call(
        "pdftotext", "-layout", "-enc", "UTF-8", @path, "-"
      )

      coordinates = @runner.call(
        "pdftotext", "-bbox-layout", "-enc", "UTF-8", @path, "-"
      )

      image_inventory = @runner.call(
        "pdfimages", "-list", @path
      )

      pages = split_pages(text, metadata.fetch(:page_count))
      layout_pages = split_pages(layout, metadata.fetch(:page_count))

      images = parse_images(image_inventory)

      page_results = pages.each_with_index.map do |page_text, index|
        page_number = index + 1
        characters = page_text.gsub(/\s/, "").length

        {
          number: page_number,
          text: page_text,
          layout_text: layout_pages.fetch(index),
          text_characters: characters,
          low_text: characters < MIN_TEXT_CHARACTERS,
          image_count: images.count { |image| image[:page] == page_number }
        }
      end

      warnings = []

      low_text_pages = page_results.select { |page| page[:low_text] }
                                   .map { |page| page[:number] }

      if low_text_pages.any?
        warnings << "Paginas com pouco texto: #{low_text_pages.join(', ')}"
      end

      metadata.merge(
        pages: page_results,
        coordinates_xml: coordinates,
        images: images,
        low_text_pages: low_text_pages,
        possible_ocr_required: low_text_pages.any?,
        warnings: warnings,
        duration_seconds: (
          Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
        ).round(3)
      )

    rescue PdfValidator::Error, CommandRunner::Error => error
      raise Error, error.message
    end

    private

    def split_pages(text, expected)
      pages = text.split("\f", -1)
      pages.pop if pages.last == "" && pages.size > expected

      unless pages.size == expected
        raise Error, "Quantidade de paginas extraidas divergente."
      end

      pages
    end

    def parse_images(inventory)
      inventory.lines.filter_map do |line|
        fields = line.strip.split(/\s+/)

        next unless fields.size >= 5
        next unless fields[0].match?(/\A\d+\z/)
        next unless fields[1].match?(/\A\d+\z/)

        {
          page: fields[0].to_i,
          number: fields[1].to_i,
          type: fields[2],
          width: fields[3].to_i,
          height: fields[4].to_i
        }
      end
    end
  end
end
