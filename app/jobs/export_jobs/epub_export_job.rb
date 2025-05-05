module ExportJobs
  class EpubExportJob < BaseExportJob
    private
    
    def process_export
      # Update progress to 10%
      update_progress(10)
      
      # Generate the EPUB export
      @export_service.generate_epub_export(@export)
    end
  end
end