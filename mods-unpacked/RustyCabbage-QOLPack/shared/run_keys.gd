extends Reference

# Keys the pack stores in a run's save (RunData.tracked_item_effects) that
# more than one fix reads. Each is declared once here; a stored key never
# changes, or saves made before the change lose their value.

# character_wave_stats: per player, the number of waves whose end has been
# counted (wave_stats.gd cws_key). candy_bag_stats (candy_log.gd) and
# mutation_tracker (shared/mutation_log.gd) read it to tell a replayed wave
# from a new one.
const QRK_WAVES_ENDED := "qol_cws_waves_ended"
