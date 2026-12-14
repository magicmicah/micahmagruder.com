namespace :storage do
  desc "Remove unattached uploads older than seven days and retry pending deletions"
  task cleanup: :environment do
    PendingStorageDeletion.sweep
  end

  desc "List record locations containing possible standalone Active Storage URLs without writing data"
  task inventory: :environment do
    count = 0
    LegacyAttachmentInventory.each do |location|
      puts location
      count += 1
    end
    puts "#{count} fields to review"
  end
end
