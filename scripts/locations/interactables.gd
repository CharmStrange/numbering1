# 커서 스프라이트가 대상보다 위에 보이도록 자식 순서를 Cursor가 Interactables 뒤에 오도록 유지합니다. 
# 이 씬은 현재 그 순서입니다.

# Interactables은 대상별 공통 동작과 시그널을 제공합니다. 
# Cursor는 마우스 좌표를 따라가고, Area2D 시그널로 현재 겹치는 대상을 관리합니다.

class_name interactables # class_name을 통해 다른 스크립트에서도 interactables 타입을 사용
extends Area2D

signal interacted(target: interactables, interaction_id: StringName)

@export var display_name: String = "대상"
@export var interaction_id: StringName = &"inspect"
@export var required_id: StringName = &""     # 이 상호작용을 먼저 마쳐야 열린다 (선택)
@export var locked_dialogue: String = ""      # 잠겨 있을 때 대신 재생할 대사 (선택)

func interact() -> void:
	interacted.emit(self, interaction_id)
