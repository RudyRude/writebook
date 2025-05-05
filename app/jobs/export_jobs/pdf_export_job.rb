module ExportJobs
  class PdfExportJob < BaseExportJob
    private
    
    def process_export
      # Update progress to 10%
      update_progress(10)
      
      # Generate the PDF export
      @export_service.generate_pdf_export(@export)
    end
  end
end