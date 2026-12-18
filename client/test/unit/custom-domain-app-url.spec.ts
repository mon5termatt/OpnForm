import { describe, expect, it } from 'vitest'
import { hasCanonicalAppUrl } from '~/lib/utils.js'

describe('hasCanonicalAppUrl', () => {
  it('rejects the Docker default relative app URL', () => {
    expect(hasCanonicalAppUrl('/')).toBe(false)
    expect(hasCanonicalAppUrl('')).toBe(false)
    expect(hasCanonicalAppUrl(undefined)).toBe(false)
  })

  it('accepts an absolute public app URL', () => {
    expect(hasCanonicalAppUrl('https://forms.example.com')).toBe(true)
  })
})
