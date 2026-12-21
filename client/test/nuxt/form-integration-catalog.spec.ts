import { ref } from 'vue'
import { expect, it, vi } from 'vitest'
import { useFormIntegrations } from '~/composables/query/forms/useFormIntegrations'

vi.mock('@tanstack/vue-query', async importOriginal => ({
  ...await importOriginal<typeof import('@tanstack/vue-query')>(),
  useQueryClient: () => ({}),
}))
vi.mock('~/composables/useFeatureFlag.js', () => ({ useFeatureFlag: () => true }))
vi.mock('~/composables/useWorkspaceAbilities.js', () => ({
  useWorkspaceAbilities: () => ({
    currentWorkspaceTier: ref('free'),
    can: () => false,
    tierMeetsRequirement: (tier: string, requiredTier: string) => requiredTier === 'free' || tier === 'pro',
  }),
}))

it('keeps catalog integrations available on this fork regardless of workspace tier', () => {
  const formWorkspaceTier = ref('free')
  const { availableIntegrations } = useFormIntegrations({ workspaceTier: formWorkspaceTier })

  expect(useFormIntegrations().availableIntegrations.value.get('slack').requires_upgrade).toBe(false)
  expect(availableIntegrations.value.get('slack').requires_upgrade).toBe(false)

  formWorkspaceTier.value = 'pro'
  expect(availableIntegrations.value.get('slack').requires_upgrade).toBe(false)
})
