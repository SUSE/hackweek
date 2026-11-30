require 'rails_helper'
require_relative 'spec_helpers'

describe UpdateProjectTool do
  let(:user) { create(:user) }
  let(:project) { create(:idea, originator: user) }

  it 'updates the description for the originator' do
    response = call_tool(described_class, { project_id: project.id, description: 'fresh details' }, user)

    expect(response.error?).to be(false)
    expect(project.reload.description).to eq('fresh details')
  end

  it 'updates the title for the originator' do
    response = call_tool(described_class, { project_id: project.id, title: 'Renamed Project' }, user)

    expect(response.error?).to be(false)
    expect(project.reload.title).to eq('Renamed Project')
  end

  it 'updates the description for a project member via slug' do
    membered = create(:project, users: [user])

    response = call_tool(described_class, { project_id: membered.url, description: 'member edit' }, user)

    expect(response.error?).to be(false)
    expect(membered.reload.description).to eq('member edit')
  end

  it 'allows admins to update projects' do
    admin = create(:admin)

    response = call_tool(described_class, { project_id: project.id, description: 'admin touch' }, admin)

    expect(response.error?).to be(false)
    expect(project.reload.description).to eq('admin touch')
  end

  it 'denies uniformly for stranger users' do
    stranger = create(:user)
    response = nil

    expect do
      response = call_tool(described_class, { project_id: project.id, description: 'hijack' }, stranger)
    end.not_to(change { project.reload.description })

    expect(response).to be_denied
  end

  it 'denies uniformly for guests' do
    expect(call_tool(described_class, { project_id: project.id, description: 'guest edit' }, User.new)).to be_denied
  end

  it 'denies uniformly for read-scoped tokens' do
    expect(call_tool(described_class, { project_id: project.id, description: 'read token' }, user,
                     scope: 'read')).to be_denied
  end

  it 'denies uniformly for unknown projects' do
    expect(call_tool(described_class, { project_id: 999_999, description: 'ghost' }, user)).to be_denied
  end

  it 'denies float-like ids instead of truncating' do
    expect(call_tool(described_class, { project_id: '1.5', description: 'float' }, user)).to be_denied
  end

  it 'returns an error response when neither title nor description is provided' do
    response = call_tool(described_class, { project_id: project.id }, user)

    expect(response.error?).to be(true)
    expect(response_text(response)).to match(/at least one of title or description/i)
  end

  it 'returns an error response on record invalid' do
    response = call_tool(described_class, { project_id: project.id, title: '123' }, user)

    expect(response.error?).to be(true)
    expect(response_text(response)).to match(/could not update project/i)
  end

  it 'returns an error response on record not unique' do
    allow(Project).to receive(:find_by).and_return(project)
    allow(project).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique.new('duplicate'))

    response = call_tool(described_class, { project_id: project.id, title: 'Unique Error' }, user)

    expect(response.error?).to be(true)
    expect(response_text(response)).to match(/duplicate/i)
  end
end
