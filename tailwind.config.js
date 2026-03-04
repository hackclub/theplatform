module.exports = {
  content: [
    './app/views/**/*.erb',
    './app/helpers/**/*.rb',
    './app/assets/stylesheets/**/*.css',
    './app/javascript/**/*.js'
  ],
  theme: {
    extend: {
      colors: {
        // Hack Club Brand Colors
        'hc-black': '#1a1a1a',
        'hc-yellow': '#fbbf24',
        'hc-yellow-dark': '#f59e0b',
        
        // NYC Subway Line Colors
        'subway-blue': '#0039A6',
        'subway-orange': '#FF6319',
        'subway-red': '#EE352E',
        'subway-green': '#00933C',
        'subway-yellow': '#FCCC0A',
        
        // Legacy primary colors (keep for compatibility)
        primary: {
          50: '#eff6ff',
          100: '#dbeafe',
          200: '#bfdbfe',
          300: '#93c5fd',
          400: '#60a5fa',
          500: '#3b82f6',
          600: '#2563eb',
          700: '#1d4ed8',
          800: '#1e40af',
          900: '#1e3a8a',
        },
      },
      fontFamily: {
        sans: ['Inter', 'system-ui', '-apple-system', 'sans-serif'],
      },
    },
  },
  plugins: [],
}
