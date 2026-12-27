class CommercialPagesController < ApplicationController
  before_action :load_public_details

  def terms
  end

  def privacy
  end

  def support
  end

  private

  def load_public_details
    @commercial_details = CommercialPolicy.public_details
  end
end
