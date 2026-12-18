import type { CertEntry } from '@/types'

export const credlyProfile = 'https://www.credly.com/users/ummit.kin'

export const certs: CertEntry[] = [
  {
    title: 'Jr Penetration Tester (PT1)',
    issuer: 'TryHackMe',
    description:
      'A 48-hour practical exam in three sections. It covers finding, exploiting, and reporting vulnerabilities in a simulated penetration test. Passed in November 2026.',
    credlyBadgeId: '61869e81-1f9e-41b6-bbfc-88d967efebd1',
    links: [
      {
        text: 'Credly badge',
        href: 'https://www.credly.com/badges/61869e81-1f9e-41b6-bbfc-88d967efebd1',
        icon: 'i-simple-icons-credly',
      },
      {
        text: 'TryHackMe certificate',
        href: 'https://tryhackme.com/certification/certificate/3ba352bd-6448-43ea-b688-7e0fdb7ff463',
        icon: 'i-simple-icons-tryhackme',
      },
      {
        text: 'Exam review',
        href: '/musings/pt1-review',
        icon: 'i-ri-book-2-line',
      },
      {
        text: 'Certificate PDF',
        href: 'https://assets.tryhackme.com/certification-certificate/6b09600a191c52e7ebca53e0.pdf',
        icon: 'i-ri-file-pdf-2-line',
      },
    ],
  },
]
