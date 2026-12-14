namespace :storage do
  desc "Remove unattached uploads older than seven days and retry pending deletions"
  task cleanup: :environment do
    PendingStorageDeletion.sweep
  end
end
