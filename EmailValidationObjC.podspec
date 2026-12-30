Pod::Spec.new do |s|
  s.name = 'EmailValidationObjC'
  s.version = '1.0.1'
  s.summary = 'The official Objective-C client for the email-validation.org API.'
  s.description = 'Validate addresses, run bulk jobs, read credits, usage and status, and verify webhooks. Foundation only.'
  s.homepage = 'https://email-validation.org/docs/sdks/objective-c/'
  s.license = { :type => 'MIT', :file => 'LICENSE' }
  s.author = { 'email-validation.org' => 'support@email-validation.org' }
  s.source = { :git => 'https://github.com/email-validation-dev/email-validation-objc.git', :tag => "v#{s.version}" }
  s.osx.deployment_target = '11.0'
  s.ios.deployment_target = '14.0'
  s.requires_arc = true
  s.module_name = 'EmailValidationObjC'
  s.source_files = 'include/EmailValidationObjC/*.h', 'src/*.{h,m}'
  s.public_header_files = 'include/EmailValidationObjC/*.h'
  s.private_header_files = 'src/EVAInternal.h'
  s.header_dir = 'EmailValidationObjC'
  s.frameworks = 'Foundation'
end
