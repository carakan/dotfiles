-- vim-projectionist — Rails/Elixir/Ember navigation (phase 2)
-- Ported verbatim from legacy vimrc.local (g:rails_projections + g:projectionist_heuristics).
-- Every key/template string is byte-identical to the vimscript original.
local M = {}
function M.setup()
  if not vim.g.rails_projections then
    vim.g.rails_projections = {
      ['app/models/*.rb'] = {
        test = { 'spec/models/{}_spec.rb', 'test/models/{}_test.rb' },
        alternate = { 'spec/models/{}_spec.rb', 'test/models/{}_test.rb' },
      },
      ['app/controllers/*_controller.rb'] = {
        test = {
          'spec/controllers/{}_controller_spec.rb',
          'test/controllers/{}_controller_test.rb',
          'spec/requests/{}_spec.rb',
        },
        alternate = {
          'spec/controllers/{}_controller_spec.rb',
          'test/controllers/{}_controller_test.rb',
          'spec/requests/{}_spec.rb',
        },
      },
      ['app/services/*.rb'] = {
        command = 'service',
        test = { 'spec/services/%s_spec.rb', 'test/services/%s_test.rb' },
        alternate = { 'spec/services/{}_spec.rb', 'test/services/{}_test.rb' },
        template = { 'class {camelcase|capitalize|colons}Service', 'end' },
      },
      ['app/queries/*_query.rb'] = {
        command = 'query',
        test = { 'spec/queries/%s_spec.rb', 'test/queries/%s_test.rb' },
      },
      ['spec/requests/*_spec.rb'] = {
        template = {
          "require 'rails_helper'",
          '',
          'RSpec.describe "{underscore|capitalize|blank}", type: :request do',
          'end',
        },
        type = 'integration test',
      },
      ['spec/controllers/*_spec.rb'] = {
        command = 'controller',
        alternate = 'app/controllers/{}_controller.rb',
        template = {
          "require 'rails_helper'",
          '',
          'RSpec.describe {camelcase|capitalize|colons}, type: :controller do',
          'end',
        },
      },
      ['spec/models/*_spec.rb'] = {
        command = 'model',
        alternate = 'app/models/{}.rb',
        template = {
          "require 'rails_helper'",
          '',
          'RSpec.describe {camelcase|capitalize|colons}, type: :model do',
          'end',
        },
      },
      ['spec/services/*_spec.rb'] = {
        command = 'services',
        alternate = 'app/services/{}.rb',
        template = {
          "require 'rails_helper'",
          '',
          'RSpec.describe {camelcase|capitalize|colons} do',
          'end',
        },
      },
      ['spec/lib/*_spec.rb'] = {
        alternate = 'app/lib/{}.rb',
        template = {
          "require 'rails_helper'",
          '',
          'RSpec.describe {camelcase|capitalize|colons} do',
          'end',
        },
      },
      ['spec/features/*_spec.rb'] = { command = 'feature' },
    }
  end

  if not vim.g.projectionist_heuristics then
    vim.g.projectionist_heuristics = {
      ['&mix.exs'] = {
        ['lib/*.ex'] = {
          type = 'lib',
          alternate = { 'spec/{}_spec.exs', 'test/{}_test.exs' },
        },
        ['spec/*_spec.exs'] = {
          type = 'spec',
          alternate = 'lib/{}.ex',
          dispatch = "mix espec spec/{}_spec.exs`=v:lnum ? ':'.v:lnum : ''`",
        },
        ['spec/spec_helper.exs'] = { type = 'spec' },
        ['test/*_test.exs'] = {
          type = 'test',
          alternate = 'lib/{}.ex',
          dispatch = "mix test test/{}_test.exs`=v:lnum ? ':'.v:lnum : ''`",
        },
        ['test/test_helper.exs'] = { type = 'test' },
        ['mix.exs'] = {
          type = 'lib',
          alternate = 'mix.lock',
          dispatch = 'mix deps.get',
        },
        ['mix.lock'] = { alternate = 'mix.exs' },
        ['*'] = {
          make = 'mix',
          console = 'iex -S mix',
        },
      },
      ['ember-cli-build.js'] = {
        ['app/routes/*.js'] = {
          type = 'route',
          template = {
            "import Ember from 'ember';",
            '',
            'export default Ember.Route.extend({',
            '});',
          },
          alternate = 'app/templates/{}.hbs',
        },
        ['app/controllers/*.js'] = {
          type = 'controller',
          template = {
            "import Ember from 'ember';",
            '',
            "export default Ember.Controller.extend({",
            '});',
          },
          alternate = 'app/templates/{}.hbs',
        },
        ['app/templates/components/*.hbs'] = {
          alternate = 'tests/integration/components/{}-test.js',
        },
        ['app/components/*.js'] = {
          type = 'component',
          template = {
            "import Ember from 'ember';",
            '',
            'export default Ember.Component.extend({',
            '});',
          },
          alternate = 'app/templates/components/{}.hbs',
        },
        ['app/templates/*.js'] = {
          type = 'template',
          template = { '{{outlet}}' },
        },
        ['app/mixins/*.js'] = {
          type = 'mixin',
          template = {
            "import Ember from 'ember';",
            '',
            'export default Ember.Mixin.extend({',
            '});',
          },
        },
        ['app/models/*.js'] = {
          type = 'model',
          template = {
            "import DS from 'ember-data';",
            '',
            'export default DS.Model.extend({',
            '});',
          },
          alternate = 'app/adapters/{}.js',
        },
        ['app/adapters/*.js'] = {
          type = 'adapter',
          template = {
            "import ApplicationAdapter from './application';",
            '',
            'export default ApplicationAdapter.extend({',
            '});',
          },
          alternate = 'app/serializers/{}.js',
        },
        ['app/services/*.js'] = {
          type = 'service',
          template = {
            "import Ember from 'Ember';",
            '',
            'export default Ember.Service.extend({',
            '});',
          },
        },
        ['app/serializers/*.js'] = {
          type = 'serializer',
          template = {
            "import ApplicationSerializer from './application';",
            '',
            'export default ApplicationSerializer.extend({',
            '});',
          },
          alternate = 'app/models/{}.js',
        },
        ['app/mirage/factories/*.js'] = {
          type = 'factory',
          template = {
            "import Mirage from 'ember-cli-mirage';",
            '',
            'export default Mirage.Factory.extend({',
            '});',
          },
          alternate = 'app/models/{}.js',
        },
        ['tests/unit/models/*-test.js'] = { alternate = 'app/models/{}.js' },
        ['tests/integration/components/*-test.js'] = { alternate = 'app/components/{}.js' },
      },
    }
  end
end
return M
