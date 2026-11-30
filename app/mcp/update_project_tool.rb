class UpdateProjectTool < MCP::Tool
  tool_name 'update_project'
  description 'Update a hackweek project (title, description) you originate or belong to.'
  input_schema(
    properties: {
      project_id: { type: %w[string integer], description: 'Project id or url slug.' },
      title: { type: 'string', description: 'New project title.' },
      description: { type: 'string', description: 'New project description (Markdown).' }
    },
    required: ['project_id']
  )
  annotations(read_only_hint: false, destructive_hint: false)

  DENIED_MESSAGE = 'Not accessible through this server'.freeze

  def self.call(project_id:, server_context:, title: nil, description: nil)
    user = user_from(server_context)
    return denied_response if guest?(user)
    return denied_response unless server_context[:scope] == 'write'

    ability = Ability.new(user)
    project = find_project(project_id)
    return denied_response unless editable?(ability, project)

    updates = {}
    updates[:title] = title.to_s.strip unless title.nil?
    updates[:description] = description.to_s.strip unless description.nil?

    return error_response('At least one of title or description must be provided.') if updates.empty?

    project.assign_attributes(updates)
    project.save!

    text_response("Updated project '#{project.title}'.")
  rescue ActiveRecord::RecordInvalid => e
    error_response("Could not update project: #{e.record.errors.full_messages.to_sentence}.")
  rescue ActiveRecord::RecordNotUnique => e
    error_response("Could not update project: #{e.message}")
  end

  class << self
    private

    def editable?(ability, project)
      !project.nil? && ability.can?(:update, project)
    end

    def user_from(server_context)
      server_context[:user] # Hash and MCP::ServerContext both answer #[]
    end

    def guest?(user)
      user.nil? || (user.respond_to?(:persisted?) && !user.persisted?)
    end

    def find_project(ref)
      Project.find_by(url: ref.to_s) || (ref.to_s.match?(/\A\d+\z/) ? Project.find_by(id: ref) : nil)
    end

    def text_response(text)
      MCP::Tool::Response.new([{ type: 'text', text: text }])
    end

    def error_response(text)
      MCP::Tool::Response.new([{ type: 'text', text: text }], error: true)
    end

    def denied_response
      MCP::Tool::Response.new([{ type: 'text', text: DENIED_MESSAGE }], error: true)
    end
  end
end
