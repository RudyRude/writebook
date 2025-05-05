module ExportJobs
  class HtmlExportJob < BaseExportJob
    private
    
    def process_export
      # Update progress to 10%
      update_progress(10)
      
      # Generate the HTML export
      @export_service.generate_html_export(@export)
    end
  end
end