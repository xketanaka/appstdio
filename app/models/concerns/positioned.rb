# 並び順（position）を持つ行。並べる範囲は、取り込む側の siblings が返す
module Positioned
  extend ActiveSupport::Concern

  included do
    scope :ordered, -> { order(:position, :id) }
  end

  # 並べる範囲の最後に置く
  def place_last
    self.position = siblings.maximum(:position).to_i + 1
    self
  end

  # 隣と入れ替える。direction は "up" / "down"。端なら何もしない
  def move!(direction)
    neighbors = siblings.where.not(id:)
    neighbor =
      if direction.to_s == "up"
        neighbors.where(position: ...position).order(position: :desc, id: :desc).first
      else
        neighbors.where(position: (position + 1)..).ordered.first
      end
    return if neighbor.nil?

    transaction do
      from = position
      update!(position: neighbor.position)
      neighbor.update!(position: from)
    end
  end
end
