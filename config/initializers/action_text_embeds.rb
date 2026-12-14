ActiveSupport.on_load(:action_text_rich_text) do
  # Rails skips syncing embeds for empty bodies. Detach after the write, in
  # the save transaction, without immediately purging potentially shared data.
  after_save do
    embeds.detach if saved_change_to_body? && body.blank? && embeds.attached?
  end
end
