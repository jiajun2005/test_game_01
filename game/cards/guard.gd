extends RefCounted

# 每张卡独立持有一个效果实例。未指定目标时强化自身。
func execute(source, target = null) -> void:
	var receiver = target if target != null else source
	receiver.血量 += 2
